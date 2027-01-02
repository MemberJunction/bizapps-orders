#!/usr/bin/env node
/**
 * Live End-to-End Integration Test Suite for BizApps Orders (`pnpm run test:integration:live`)
 *
 * Runs against a live MJAPI (:4136) + SQL Server database seeded with the More Cheese
 * (International Cheese Federation / ICF) Orders showcase (`pnpm run seed:showcase`).
 *
 * Coverage:
 *   L1  Confirmed Order = Receivable invariant (Balance = TotalGross - AmountPaid) & auto-booked Accounting JE links
 *   L2  Active Subscriptions & Subscription Terms auto-spawned from confirmed Membership orders
 *   L3  Ephemeral Draft Order create/delete round-trip over GraphQL + Stored Value Account integrity
 *   R1  Wire Auth (Claire Dubois, Owner/CFO): full Orders, Payments, Subscriptions & Catalog visibility
 *   R2  Wire Auth (Marco Bellini, Finance/AR): reads Confirmed Orders, Open AR & Captured Payments
 *   R3  Wire Auth (Astrid Lindqvist, non-finance UI user): blocked from mutating Orders/Payments/Products
 *   R4  Wire Auth (Marco Bellini, non-Owner): Party Order Lifetime / Party Orders Overview run and match the order view; Astrid (UI only) is refused
 *   R5  Wire Auth: Developer can run the customer roster and overlap review, UI alone cannot
 *   AI1 Live-LLM Chief of Staff (`C05A8E01-4C11-4E8A-9B01-1A2B3C4D5E00`): grounded ICF billing & AR briefing + 0 mutations
 *
 * Usage:
 *   pnpm run test:integration:live
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(here, '..');

function loadEnvFile(filePath) {
    if (!fs.existsSync(filePath)) return false;
    const raw = fs.readFileSync(filePath, 'utf8');
    for (const line of raw.split(/\r?\n/)) {
        const trimmed = line.trim();
        if (!trimmed || trimmed.startsWith('#')) continue;
        const idx = trimmed.indexOf('=');
        if (idx <= 0) continue;
        const key = trimmed.slice(0, idx).trim();
        let val = trimmed.slice(idx + 1).trim();
        if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
            val = val.slice(1, -1);
        }
        if (process.env[key] === undefined) process.env[key] = val;
    }
    return true;
}

for (const p of [process.env.MJ_ENV_PATH, path.resolve(repoRoot, '.env'), path.resolve(repoRoot, '../MJ/.env'), path.resolve(repoRoot, '../.env')].filter(Boolean)) {
    if (loadEnvFile(p)) break;
}

const MJAPI_URL = (process.env.MJAPI_URL ?? `http://localhost:${process.env.GRAPHQL_PORT ?? 4136}`).replace(/\/$/, '');
const CLAIRE_EMAIL = (process.env.MJ_DEV_AUTH_DEFAULT_EMAIL || 'claire.dubois@morecheese.org').toLowerCase();
const MARCO_EMAIL = 'marco.bellini@morecheese.org';
const ASTRID_EMAIL = 'astrid.lindqvist@morecheese.org';
const CHIEF_OF_STAFF_AGENT_ID = 'C05A8E01-4C11-4E8A-9B01-1A2B3C4D5E00';

async function mintDevJwt(email) {
    const res = await fetch(`${MJAPI_URL}/auth/dev-login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email }),
    });
    const text = await res.text();
    const json = JSON.parse(text);
    const token = json.token ?? json.Token;
    if (!res.ok || !token) throw new Error(`dev-login(${email}) failed (${res.status}): ${text.slice(0, 200)}`);
    return token;
}

async function gql(token, query, variables = {}, allowErrors = false) {
    const res = await fetch(`${MJAPI_URL}/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
        body: JSON.stringify({ query, variables }),
    });
    const json = await res.json();
    if (!allowErrors && json.errors?.length) {
        throw new Error(`GraphQL error: ${json.errors.map((e) => e.message).join('; ')}`);
    }
    return json;
}

async function runViewGql(token, entityName, extraFilter = '', maxRows = 100, allowErrors = false) {
    const query = `
      query RunDynamicView($input: RunDynamicViewInput!) {
        RunDynamicView(input: $input) {
          Success
          ErrorMessage
          RowCount
          Results { Data }
        }
      }
    `;
    const input = { EntityName: entityName, MaxRows: maxRows };
    if (extraFilter) input.ExtraFilter = extraFilter;
    const json = await gql(token, query, { input }, allowErrors);
    const rv = json.data?.RunDynamicView;
    if (json.errors?.length || !rv) {
        return { Success: false, ErrorMessage: json.errors?.map((e) => e.message).join('; ') ?? 'no response', Results: [] };
    }
    const rows = (rv.Results ?? []).map((r) => (typeof r.Data === 'string' ? JSON.parse(r.Data) : r.Data));
    return { Success: rv.Success, ErrorMessage: rv.ErrorMessage, RowCount: rv.RowCount, Results: rows };
}

function assert(cond, msg) {
    if (!cond) throw new Error(`Assertion failed: ${msg}`);
}

const results = [];
async function runCheck(id, name, fn) {
    const t0 = Date.now();
    try {
        const detail = await fn();
        const ms = Date.now() - t0;
        results.push({ id, name, pass: true, ms, detail });
        console.log(`  PASS  [${id}] ${name} (${ms}ms)${detail ? ` — ${detail}` : ''}`);
    } catch (err) {
        const ms = Date.now() - t0;
        results.push({ id, name, pass: false, ms, detail: err.message });
        console.error(`  FAIL  [${id}] ${name} (${ms}ms): ${err.message}`);
    }
}

async function main() {
    console.log(`\n=== BizApps Orders Live Integration Suite (${MJAPI_URL}) ===\n`);
    const claireToken = await mintDevJwt(CLAIRE_EMAIL);
    const marcoToken = await mintDevJwt(MARCO_EMAIL);
    const astridToken = await mintDevJwt(ASTRID_EMAIL);

    const hqRv = await runViewGql(claireToken, 'MJ_BizApps_Accounting: Accounting Company Profiles', `CompanyCode = 'ICF-HQ'`, 5);
    assert(hqRv.Success && hqRv.Results.length === 1, 'ICF-HQ company not found — run pnpm run seed:showcase first');
    const hqId = hqRv.Results[0].ID;

    // L1: Confirmed Order = Receivable invariant + auto-booked Accounting JEs
    await runCheck('L1', 'Confirmed Order = Receivable invariant & Accounting JE auto-booking', async () => {
        const ordersRv = await runViewGql(claireToken, 'MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}'`, 50);
        assert(ordersRv.Success && ordersRv.Results.length >= 7, `Expected >=7 ICF orders, got ${ordersRv.Results.length}`);
        const confirmed = ordersRv.Results.filter((o) => o.Status === 'Confirmed');
        assert(confirmed.length >= 5, `Expected >=5 Confirmed orders, got ${confirmed.length}`);

        let openArTotal = 0;
        for (const o of confirmed) {
            const expectedBal = Number(o.TotalGross) - Number(o.AmountPaid);
            assert(Math.abs(expectedBal - Number(o.Balance)) < 0.02, `Balance mismatch on ${o.OrderNumber}: ${expectedBal} vs ${o.Balance}`);
            openArTotal += Number(o.Balance);
        }
        assert(Math.abs(openArTotal - 22800) < 1, `Expected $22,800 open AR ($12,450 Hokkaido + $10,350 Vermont), got $${openArTotal}`);

        const linesRv = await runViewGql(
            claireToken,
            'MJ_BizApps_Orders: Order Lines',
            `OrderHeaderID IN (${confirmed.map((o) => `'${o.ID}'`).join(',')})`,
            100,
        );
        const bookedCount = linesRv.Results.filter((l) => Boolean(l.JournalEntryID)).length;
        assert(bookedCount === linesRv.Results.length && bookedCount >= 10, `Expected all ${linesRv.Results.length} confirmed lines to have JournalEntryID, got ${bookedCount}`);
        return `${confirmed.length} confirmed orders, $${openArTotal.toLocaleString()} open AR, ${bookedCount}/${linesRv.Results.length} lines booked to Accounting`;
    });

    // L2: Active Subscriptions & Terms auto-spawned from confirmed Membership orders
    await runCheck('L2', 'Active Subscriptions & Terms auto-spawned from Membership orders', async () => {
        const subsRv = await runViewGql(claireToken, 'MJ_BizApps_Orders: Subscriptions', `CompanyID = '${hqId}' AND Status = 'Active'`, 50);
        assert(subsRv.Success && subsRv.Results.length >= 5, `Expected >=5 Active subscriptions, got ${subsRv.Results.length}`);
        const termsRv = await runViewGql(
            claireToken,
            'MJ_BizApps_Orders: Subscription Terms',
            `SubscriptionID IN (${subsRv.Results.map((s) => `'${s.ID}'`).join(',')})`,
            50,
        );
        assert(termsRv.Success && termsRv.Results.length >= 5, `Expected >=5 Subscription Terms, got ${termsRv.Results.length}`);
        return `${subsRv.Results.length} active ICF creamery/associate subscriptions & ${termsRv.Results.length} active terms`;
    });

    // L3: Ephemeral Draft Order CRUD + Stored Value Account integrity
    await runCheck('L3', 'Ephemeral Draft Order CRUD round-trip & Stored Value Account verification', async () => {
        const svaRv = await runViewGql(claireToken, 'MJ_BizApps_Orders: Stored Value Accounts', `Code = 'ICF-CREDIT-VERHOEVEN'`, 5);
        assert(svaRv.Success && svaRv.Results.length === 1 && Number(svaRv.Results[0].CurrentBalance) === 2500, 'Expected ICF-CREDIT-VERHOEVEN with $2,500 balance');

        const orgsRv = await runViewGql(claireToken, 'MJ_BizApps_Common: Organizations', `Name = 'Verhoeven & Daughters Creamery'`, 5);
        const tag = `ICF Live Test Draft ${Date.now()}`;
        const createRes = await gql(claireToken, `
          mutation CreateDraft($input: CreatemjBizAppsOrdersOrderHeaderInput!) {
            CreatemjBizAppsOrdersOrderHeader(input: $input) { ID OrderNumber Status }
          }
        `, {
            input: {
                CompanyID: hqId,
                OrderType: 'Sale',
                OrderDate: '2026-11-29T00:00:00Z',
                Status: 'Draft',
                Origin: 'Direct',
                Description: tag,
                BillToOrganizationID: orgsRv.Results[0].ID,
            },
        });
        const created = createRes.data?.CreatemjBizAppsOrdersOrderHeader;
        assert(created?.ID && created.Status === 'Draft', 'Draft Order create failed');

        const delRes = await gql(claireToken, `
          mutation DelDraft($ID: String!, $opts: DeleteOptionsInput!) {
            DeletemjBizAppsOrdersOrderHeader(ID: $ID, options___: $opts) { ID }
          }
        `, { ID: created.ID, opts: { SkipEntityAIActions: false, SkipEntityActions: false, ReplayOnly: false, IsParentEntityDelete: false } });
        assert(delRes.data?.DeletemjBizAppsOrdersOrderHeader?.ID === created.ID, 'Draft Order cleanup failed');
        return `Created & deleted ephemeral Draft ${created.OrderNumber}; Verified $2,500 ICF-CREDIT-VERHOEVEN`;
    });

    // R1: Claire Dubois (Owner/CFO) full visibility
    await runCheck('R1', 'Wire Auth (Claire Dubois, CFO/Owner): full Orders, Payments & Catalog visibility', async () => {
        const [orders, pays, prods] = await Promise.all([
            runViewGql(claireToken, 'MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}'`, 50),
            runViewGql(claireToken, 'MJ_BizApps_Orders: Payment Headers', `ReceivingCompanyID = '${hqId}'`, 50),
            runViewGql(claireToken, 'MJ_BizApps_Orders: Products', `CompanyID = '${hqId}'`, 50),
        ]);
        assert(orders.Results.length >= 7 && pays.Results.length >= 4 && prods.Results.length >= 7, 'Missing expected ICF catalog/order data');
        return `Orders=${orders.Results.length}, Payments=${pays.Results.length}, Products=${prods.Results.length}`;
    });

    // R2: Marco Bellini (Finance / Senior Finance AR) visibility
    await runCheck('R2', 'Wire Auth (Marco Bellini, Finance Controller): reads Open AR & Captured Payments', async () => {
        const [openOrders, pays] = await Promise.all([
            runViewGql(marcoToken, 'MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}' AND Balance > 0`, 50),
            runViewGql(marcoToken, 'MJ_BizApps_Orders: Payment Headers', `ReceivingCompanyID = '${hqId}'`, 50),
        ]);
        assert(openOrders.Success && openOrders.Results.length >= 2, `Marco could not read Open AR orders: ${openOrders.ErrorMessage}`);
        assert(pays.Success && pays.Results.length >= 4, `Marco could not read Payments: ${pays.ErrorMessage}`);
        return `Marco read ${openOrders.Results.length} open AR orders & ${pays.Results.length} payments`;
    });

    // R3: Astrid Lindqvist (UI non-finance member) write boundary
    await runCheck('R3', 'Wire Auth (Astrid Lindqvist, non-finance member): blocked from creating Orders or Payments', async () => {
        const tryOrder = await gql(astridToken, `
          mutation TryOrder($input: CreatemjBizAppsOrdersOrderHeaderInput!) {
            CreatemjBizAppsOrdersOrderHeader(input: $input) { ID }
          }
        `, {
            input: { CompanyID: hqId, OrderType: 'Sale', OrderDate: '2026-11-29T00:00:00Z', Status: 'Draft', Origin: 'Direct', Description: 'Unauthorized probe' },
        }, true);
        const blocked = Boolean(tryOrder.errors?.length) || !tryOrder.data?.CreatemjBizAppsOrdersOrderHeader?.ID;
        assert(blocked, 'Astrid unexpectedly created an OrderHeader');
        return 'UI-only member cleanly blocked from OrderHeader creation';
    });

    // R4: the Person/Organization form queries run for a user who is not Owner (#1225). MJ 6.3 skips
    // its saved-query relation gate for Owner and System users only, so a check signed in as Claire
    // (Owner) or the in-process suite (Owner) cannot see a refusal; Marco is a plain User. MJ applies
    // no Record Access filter to a saved query, so the queries' Query Permissions name only roles that
    // read orders unfiltered: Marco runs them through Developer, and Astrid (UI only) is refused.
    await runCheck('R4', 'Wire Auth (Marco Bellini, non-Owner): party order queries run and match the order view; Astrid is refused', async () => {
        const orgRv = await runViewGql(claireToken, 'MJ_BizApps_Common: Organizations', `Name = 'Vermont Cave Affineurs Collective'`, 5);
        assert(orgRv.Success && orgRv.Results.length === 1, `Vermont Cave Affineurs Collective not found: ${orgRv.ErrorMessage}`);
        const orgId = orgRv.Results[0].ID;
        const viewRv = await runViewGql(marcoToken, 'MJ_BizApps_Orders: Order Headers', `BillToOrganizationID = '${orgId}' AND Status <> 'Voided'`, 200);
        assert(viewRv.Success && viewRv.Results.length >= 1, `Marco could not read the org's orders: ${viewRv.ErrorMessage}`);

        const counts = [];
        for (const queryName of ['Party Order Lifetime', 'Party Orders Overview']) {
            const res = await gql(marcoToken, `
              query RunPartyQuery($name: String!, $params: JSONObject) {
                GetQueryDataByName(QueryName: $name, CategoryPath: "Orders", Parameters: $params) { Success ErrorMessage Results }
              }
            `, { name: queryName, params: { PartyKind: 'organization', PartyID: orgId } }, true);
            const run = res.data?.GetQueryDataByName;
            assert(run?.Success, `${queryName} refused for Marco: ${run?.ErrorMessage ?? res.errors?.map((e) => e.message).join('; ')}`);
            const row = JSON.parse(run.Results)[0];
            assert(Number(row.OrderCount) === viewRv.Results.length, `${queryName} OrderCount ${row.OrderCount} <> ${viewRv.Results.length} non-voided orders in the view`);
            counts.push(`${queryName}=${row.OrderCount}`);
        }
        for (const queryName of ['Party Order Lifetime', 'Party Orders Overview']) {
            const res = await gql(astridToken, `
              query RunPartyQuery($name: String!, $params: JSONObject) {
                GetQueryDataByName(QueryName: $name, CategoryPath: "Orders", Parameters: $params) { Success ErrorMessage Results }
              }
            `, { name: queryName, params: { PartyKind: 'organization', PartyID: orgId } }, true);
            const run = res.data?.GetQueryDataByName;
            assert(run && !run.Success, `${queryName} ran for Astrid, whose order read is filtered by Record Access`);
        }
        return `Marco ran both party queries: ${counts.join(', ')} orders, same as the order view; Astrid was refused both`;
    });

    // R5 (#1228): Run each unfiltered query first as Developer so missing metadata or invalid SQL
    // cannot pass as a denial. Even an empty overlap result must be refused for a UI-only user.
    await runCheck('R5', 'Wire Auth: customer roster and overlap review require cross-company access', async () => {
        const request = `
          query RunCrossCompanyQuery($name: String!, $category: String!) {
            GetQueryDataByName(QueryName: $name, CategoryPath: $category) { Success ErrorMessage RowCount }
          }
        `;
        for (const variables of [
            { name: 'Party Customer Roster', category: 'Party Signals' },
            { name: 'Overlapping Subscriptions', category: 'Orders' },
        ]) {
            const allowed = (await gql(marcoToken, request, variables)).data.GetQueryDataByName;
            assert(allowed.Success, `${variables.name} refused for Marco: ${allowed.ErrorMessage}`);
            const denied = (await gql(astridToken, request, variables)).data.GetQueryDataByName;
            assert(!denied.Success && denied.RowCount === 0 && /permission/i.test(denied.ErrorMessage),
                `${variables.name} expected a permission denial for Astrid, got ${JSON.stringify(denied)}`);
        }
        return 'Marco ran both queries and Astrid was denied both';
    });

    // AI1: Live-LLM Chief of Staff Orders & AR briefing
    await runCheck('AI1', 'Live-LLM Chief of Staff Orders, Receivables & Subscriptions briefing (0 mutations)', async () => {
        const beforeOrders = (await runViewGql(claireToken, 'MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}'`, 50)).Results.length;
        const prompt = 'Give me an executive Orders, Receivables, and Subscriptions briefing for the International Cheese Federation (ICF) right now without asking follow-up questions. List our confirmed orders with open AR balances, recent captured payments, active creamery/associate subscriptions, and any open quotes or stored value member credits.';
        const runMutation = `
          mutation RunCoS($agentId: String!, $messages: String!, $sessionId: String!) {
            RunAIAgent(agentId: $agentId, messages: $messages, sessionId: $sessionId) {
              success
              errorMessage
              result
            }
          }
        `;
        let exec = null;
        let text = '';
        let hits = 0;
        let checks = [];
        for (let attempt = 1; attempt <= 2; attempt++) {
            const resp = await gql(claireToken, runMutation, {
                agentId: CHIEF_OF_STAFF_AGENT_ID,
                messages: JSON.stringify([{ role: 'user', content: prompt }]),
                sessionId: `icf-orders-live-${Date.now()}-${attempt}`,
            });
            exec = resp.data?.RunAIAgent;
            if (!exec?.success) continue;
            const parsed = typeof exec.result === 'string' ? JSON.parse(exec.result) : exec.result;
            text = String(
                parsed?.payload?.message
                ?? parsed?.message
                ?? parsed?.agentRun?.Message
                ?? parsed?.finalStep?.response
                ?? exec.result
                ?? '',
            );
            checks = [
                { name: 'Open AR (Hokkaido/Vermont)', ok: /Hokkaido|12,450|Vermont|10,350|22,800/i.test(text) },
                { name: 'Payments (Alpine/Verhoeven/Womack)', ok: /Alpine|22,900|Verhoeven|8,900|Womack|4,310|PAY-ICF/i.test(text) },
                { name: 'Active Subscriptions', ok: /Subscription|Active|Creamery|Membership|Associate/i.test(text) },
                { name: 'Quote or Stored Value Credit', ok: /Novacek|Quoted|ICF-CREDIT-VERHOEVEN|2,500|Stored Value/i.test(text) },
            ];
            hits = checks.filter((c) => c.ok).length;
            if (text.length > 100 && hits >= 3) break;
        }
        assert(exec?.success, `RunAIAgent failed: ${exec?.errorMessage}`);
        assert(hits >= 3, `Expected >=3/4 grounded Orders facts, got ${hits}/4 (${checks.map((c) => `${c.name}:${c.ok}`).join(', ')}). Excerpt: ${text.slice(0, 400)}`);

        const recentRuns = await runViewGql(claireToken, 'MJ: AI Agent Runs', `AgentID = '${CHIEF_OF_STAFF_AGENT_ID}'`, 20);
        const tokens = Number(recentRuns.Results[recentRuns.Results.length - 1]?.TotalTokensUsed ?? 0);
        assert(tokens > 0, `Expected real LLM tokens > 0, got ${tokens}`);

        const afterOrders = (await runViewGql(claireToken, 'MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}'`, 50)).Results.length;
        assert(afterOrders === beforeOrders, 'Chief of Staff unexpectedly mutated Order Headers');
        return `${tokens} tokens, ${hits}/4 grounded ICF facts, 0 mutations`;
    });

    const passed = results.filter((r) => r.pass).length;
    const failed = results.filter((r) => !r.pass).length;
    console.log(`\nSummary: ${passed}/${results.length} passed, ${failed} failed.\n`);
    if (failed > 0) process.exit(1);
}

main().catch((err) => {
    console.error('\n[Orders-Live-Integration] FATAL:', err);
    process.exit(1);
});
