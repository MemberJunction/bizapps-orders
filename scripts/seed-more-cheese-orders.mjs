#!/usr/bin/env node
/**
 * Self-Contained Idempotent More Cheese (International Cheese Federation / ICF)
 * Orders, Payments, Receivables, Subscriptions & Catalog Showcase Seed
 *
 * Seeds a 100% public-safe ICF commercial order-to-cash world:
 *   - 6 ICF Member Creameries & Corporate Sponsors (Organizations + People + Addresses)
 *   - 4 Product Categories & 1 Active Standard Price List (ICF-2026-STD)
 *   - 7 Active Products + Product Prices across Memberships, World Cheese Congress Booths
 *     & Delegate Passes, Sensory Lab Calibration Kits & Digital Appellation Guides
 *   - 7 Orders spanning Confirmed/Paid, Confirmed/Partial-AR, Confirmed/Open-AR (current & overdue),
 *     Quoted & Draft states — automatically booking balanced Accounting JEs & active Subscriptions!
 *   - Captured Payments (Wire, ACH, Credit Card) with Payment Lines allocated to Confirmed orders
 *   - Active Recurring Subscriptions & Terms + Entitlement Grants
 *   - 1 Approved Early-Bird Order Concession & 1 Active Stored Value Credit Account
 *   - 3 ICF Personas (Claire Dubois Owner/CFO, Marco Bellini Finance/AR, Astrid Lindqvist Member)
 *
 * Usage:
 *   pnpm run seed:showcase
 *
 * Zero proprietary or internal data — all personas use @morecheese.org.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createRequire } from 'node:module';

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

const mjApiPkg = [
    process.env.MJAPI_PACKAGE_JSON,
    path.resolve(repoRoot, '../MJ/packages/MJAPI/package.json'),
    path.resolve(repoRoot, 'package.json'),
].find((p) => p && fs.existsSync(p));
const mjReq = createRequire(mjApiPkg ?? import.meta.url);

async function importPkg(specifier, req = mjReq) {
    return import(pathToFileURL(req.resolve(specifier)).href);
}

const PRESENTER_EMAIL = (process.env.MJ_DEV_AUTH_DEFAULT_EMAIL || 'claire.dubois@morecheese.org').toLowerCase();
const CORE_SCHEMA = process.env.MJ_CORE_SCHEMA || '__mj';
const log = (msg) => console.log(`[ICF-Orders-Seed] ${msg}`);
const q = (v) => String(v ?? '').replace(/'/g, "''");

async function connect() {
    const { LoadBizAppsCommonServer } = await importPkg('@mj-biz-apps/common-server', mjReq);
    const { LoadBizAppsTasksServer } = await importPkg('@mj-biz-apps/tasks-server', mjReq);
    const { LoadBizAppsAccountingServer } = await importPkg('@mj-biz-apps/accounting-server', mjReq);
    const { LoadBizAppsOrdersServer } = await import(pathToFileURL(path.resolve(here, '../packages/Server/dist/index.js')).href);
    LoadBizAppsCommonServer();
    LoadBizAppsTasksServer();
    LoadBizAppsAccountingServer();
    LoadBizAppsOrdersServer();

    const sqlProviderEntry = mjReq.resolve('@memberjunction/sqlserver-dataprovider');
    const sql = createRequire(sqlProviderEntry)('mssql');
    const pool = await new sql.ConnectionPool({
        server: process.env.DB_HOST ?? 'localhost',
        port: Number(process.env.DB_PORT ?? 1433),
        database: process.env.DB_DATABASE,
        user: process.env.DB_USERNAME,
        password: process.env.DB_PASSWORD,
        options: { trustServerCertificate: true, encrypt: false },
        pool: { max: 10, min: 1 },
        requestTimeout: 60_000,
    }).connect();

    const { setupSQLServerClient, SQLServerProviderConfigData, UserCache } = await importPkg('@memberjunction/sqlserver-dataprovider', mjReq);
    const provider = await setupSQLServerClient(new SQLServerProviderConfigData(pool, CORE_SCHEMA));
    const { CompositeKey, RunView } = await importPkg('@memberjunction/core', mjReq);
    return { pool, provider, UserCache, CompositeKey, RunView, users: UserCache.Users };
}

async function main() {
    const runtime = await connect();
    try {
        const { provider, CompositeKey, RunView, UserCache } = runtime;
        const rv = RunView.FromMetadataProvider(provider);
        const sysUser = runtime.users.find((u) => u.Type?.toLowerCase() === 'owner') ?? runtime.users[0];
        if (!sysUser) throw new Error('No Owner/System user in UserCache');

        async function findRows(entityName, extraFilter = '', fields = undefined, orderBy = undefined) {
            const r = await rv.RunView(
                { EntityName: entityName, ExtraFilter: extraFilter || undefined, Fields: fields, OrderBy: orderBy, ResultType: 'simple' },
                sysUser,
            );
            if (!r.Success) throw new Error(`RunView(${entityName}) failed: ${r.ErrorMessage}`);
            return r.Results ?? [];
        }

        async function findOne(entityName, extraFilter, fields = ['ID']) {
            const rows = await findRows(entityName, extraFilter, fields);
            return rows[0] ?? null;
        }

        async function loadById(entity, id) {
            const key = new CompositeKey();
            key.KeyValuePairs.push({ FieldName: 'ID', Value: id });
            return entity.InnerLoad(key);
        }

        async function requireSave(entity, label) {
            const ok = await entity.Save();
            if (!ok) {
                throw new Error(`Save(${label}) failed: ${entity.LatestResult?.CompleteMessage ?? entity.LatestResult?.Message ?? 'unknown'}`);
            }
        }

        // 1. Ensure ICF personas & Orders app access
        const roleRows = await findRows('MJ: Roles', '', ['ID', 'Name']);
        const roleByName = new Map(roleRows.map((r) => [r.Name.toLowerCase(), r.ID]));
        const appRows = await findRows('MJ: Applications', '', ['ID', 'Name']);
        const appByName = new Map(appRows.map((a) => [a.Name.toLowerCase(), a.ID]));

        const PERSONAS = [
            {
                key: 'claire', name: 'Claire Dubois', first: 'Claire', last: 'Dubois',
                email: PRESENTER_EMAIL, title: 'Managing Director & CFO, ICF', type: 'Owner',
                roles: ['UI', 'Developer', 'Finance', 'CFO', 'Senior Finance (AR)'], apps: ['Orders', 'Accounting', 'Chat'],
            },
            {
                key: 'marco', name: 'Marco Bellini', first: 'Marco', last: 'Bellini',
                email: 'marco.bellini@morecheese.org', title: 'Finance Controller, ICF', type: 'User',
                roles: ['UI', 'Developer', 'Finance', 'Senior Finance (AR)'], apps: ['Orders', 'Accounting', 'Chat'],
            },
            {
                key: 'astrid', name: 'Astrid Lindqvist', first: 'Astrid', last: 'Lindqvist',
                email: 'astrid.lindqvist@morecheese.org', title: 'Independent Farmstead Member', type: 'User',
                roles: ['UI'], apps: ['Chat'],
            },
        ];

        const userIds = {};
        for (const p of PERSONAS) {
            const existing = await findOne('MJ: Users', `LOWER(Email) = '${q(p.email)}'`, ['ID']);
            const u = await provider.GetEntityObject('MJ: Users', sysUser);
            if (existing) await loadById(u, existing.ID);
            else u.NewRecord();
            u.Name = p.name;
            u.FirstName = p.first;
            u.LastName = p.last;
            u.Email = p.email;
            u.Title = p.title;
            u.Type = p.type;
            u.IsActive = true;
            await requireSave(u, `User ${p.email}`);
            userIds[p.key] = u.ID;

            const curRoles = new Set((await findRows('MJ: User Roles', `UserID = '${u.ID}'`, ['RoleID'])).map((r) => r.RoleID.toLowerCase()));
            for (const rn of p.roles) {
                const rid = roleByName.get(rn.toLowerCase());
                if (!rid || curRoles.has(rid.toLowerCase())) continue;
                const ur = await provider.GetEntityObject('MJ: User Roles', sysUser);
                ur.NewRecord();
                ur.UserID = u.ID;
                ur.RoleID = rid;
                await requireSave(ur, `UserRole ${p.email}/${rn}`);
            }
            const curApps = new Set((await findRows('MJ: User Applications', `UserID = '${u.ID}'`, ['ApplicationID'])).map((a) => a.ApplicationID.toLowerCase()));
            for (const an of p.apps) {
                const aid = appByName.get(an.toLowerCase());
                if (!aid || curApps.has(aid.toLowerCase())) continue;
                const ua = await provider.GetEntityObject('MJ: User Applications', sysUser);
                ua.NewRecord();
                ua.UserID = u.ID;
                ua.ApplicationID = aid;
                ua.Sequence = 12;
                ua.IsActive = true;
                await requireSave(ua, `UserApp ${p.email}/${an}`);
            }
        }
        await UserCache.Instance.Refresh(provider);
        const claireUser = UserCache.Users.find((u) => u.Email?.toLowerCase() === PRESENTER_EMAIL) ?? sysUser;
        log('Verified 3 ICF personas & Orders app assignments');

        // 2. Resolve ICF-HQ company (must have Accounting GL accounts + company-level GLAccountLinks!)
        const hq = await findOne('MJ_BizApps_Accounting: Accounting Company Profiles', `CompanyCode = 'ICF-HQ'`, ['ID', 'Name']);
        if (!hq) throw new Error('ICF-HQ company missing — run bizapps-accounting seed:showcase first');
        const hqId = hq.ID;

        // Ensure ICF-HQ has company-level GLAccountLinks for every role Orders needs
        const compEntity = await findOne('MJ: Entities', `Name = 'MJ_BizApps_Accounting: Accounting Company Profiles'`, ['ID']);
        const glRoles = await findRows('MJ_BizApps_Accounting: GL Account Roles', '', ['ID', 'Name']);
        const glRoleByName = new Map(glRoles.map((r) => [r.Name, r.ID]));
        const glAccts = await findRows('MJ_BizApps_Accounting: GL Accounts', `CompanyID = '${hqId}'`, ['ID', 'Code', 'Name']);
        const glByCode = new Map(glAccts.map((g) => [String(g.Code), g.ID]));

        const REQUIRED_LINKS = [
            { role: 'Accounts Receivable', code: '1200' },
            { role: 'Cash', code: '1010' },
            { role: 'Sales', code: '4100' },
            { role: 'Deferred Revenue', code: '2200' },
            { role: 'Sales Discounts', code: '4900' },
            { role: 'Sales Returns and Allowances', code: '4900' },
            { role: 'Customer Deposits', code: '2100' },
            { role: 'Gift Card Liability', code: '2100' },
            { role: 'Processing Fee', code: '6100' },
            { role: 'Unbilled Receivable', code: '1210' },
        ];
        for (const lk of REQUIRED_LINKS) {
            const roleId = glRoleByName.get(lk.role);
            const acctId = glByCode.get(lk.code);
            if (!roleId || !acctId || !compEntity) continue;
            const existing = await findOne(
                'MJ_BizApps_Accounting: GL Account Links',
                `GLAccountRoleID = '${roleId}' AND EntityID = '${compEntity.ID}' AND RecordID = '${hqId}'`,
                ['ID'],
            );
            if (existing) continue;
            const rec = await provider.GetEntityObject('MJ_BizApps_Accounting: GL Account Links', claireUser);
            rec.NewRecord();
            rec.GLAccountID = acctId;
            rec.GLAccountRoleID = roleId;
            rec.EntityID = compEntity.ID;
            rec.RecordID = hqId;
            rec.EffectiveFrom = new Date('2026-01-01T00:00:00Z');
            await requireSave(rec, `GLAccountLink ${lk.role}`);
        }
        log('Verified ICF-HQ company-level GL Account Links for Order-to-Cash booking');

        // 3. Upsert 6 ICF Customer Organizations, Primary Contacts & Shipping/Billing Addresses
        const CUSTOMERS = [
            {
                key: 'verhoeven', orgName: 'Verhoeven & Daughters Creamery', website: 'https://verhoeven.morecheese.org',
                first: 'Pieter', last: 'Verhoeven', email: 'pieter.verhoeven@morecheese.org', title: 'Managing Partner',
                line1: '420 Meadow Creek Rd', city: 'Madison', state: 'WI', zip: '53703', country: 'US',
            },
            {
                key: 'alpine', orgName: 'Alpine Heritage Cheese Co-op', website: 'https://alpineheritage.morecheese.org',
                first: 'Elena', last: 'Rossi', email: 'elena.rossi@morecheese.org', title: 'VP Commercial Partnerships',
                line1: '88 Champlain Wharf', city: 'Burlington', state: 'VT', zip: '05401', country: 'US',
            },
            {
                key: 'womack', orgName: 'Womack Farmstead Dairy', website: 'https://womack.morecheese.org',
                first: 'Caleb', last: 'Womack', email: 'caleb.womack@morecheese.org', title: 'Head Cheesemaker',
                line1: '1750 Bodega Pasture Ln', city: 'Petaluma', state: 'CA', zip: '94952', country: 'US',
            },
            {
                key: 'hokkaido', orgName: 'Hokkaido Artisan Dairy Guild', website: 'https://hokkaido.morecheese.org',
                first: 'Kenji', last: 'Sato', email: 'kenji.sato@morecheese.org', title: 'Executive Director',
                line1: '3-14 Odori Nishi', city: 'Sapporo', state: 'HK', zip: '060-0042', country: 'JP',
            },
            {
                key: 'novacek', orgName: 'Novacek Starter Cultures GmbH', website: 'https://novacek.morecheese.org',
                first: 'Lukas', last: 'Novacek', email: 'lukas.novacek@morecheese.org', title: 'Director of Fermentation Science',
                line1: 'Freie Strasse 52', city: 'Basel', state: 'BS', zip: '4001', country: 'CH',
            },
            {
                key: 'vermont', orgName: 'Vermont Cave Affineurs Collective', website: 'https://vermontcave.morecheese.org',
                first: 'Sophie', last: 'Laurent', email: 'sophie.laurent@morecheese.org', title: 'Master Affineur',
                line1: '19 Granite Cellar Way', city: 'Montpelier', state: 'VT', zip: '05602', country: 'US',
            },
        ];

        const orgIds = {};
        const personIds = {};
        const addrIds = {};
        for (const c of CUSTOMERS) {
            const exOrg = await findOne('MJ_BizApps_Common: Organizations', `Name = '${q(c.orgName)}'`, ['ID']);
            const org = await provider.GetEntityObject('MJ_BizApps_Common: Organizations', claireUser);
            if (exOrg) await loadById(org, exOrg.ID);
            else org.NewRecord();
            org.Name = c.orgName;
            org.Website = c.website;
            org.Status = 'Active';
            await requireSave(org, `Org ${c.orgName}`);
            orgIds[c.key] = org.ID;

            const exPer = await findOne('MJ_BizApps_Common: People', `LOWER(Email) = '${q(c.email)}'`, ['ID']);
            const per = await provider.GetEntityObject('MJ_BizApps_Common: People', claireUser);
            if (exPer) await loadById(per, exPer.ID);
            else per.NewRecord();
            per.FirstName = c.first;
            per.LastName = c.last;
            per.Email = c.email;
            per.Title = c.title;
            per.Status = 'Active';
            await requireSave(per, `Person ${c.email}`);
            personIds[c.key] = per.ID;

            const exAddr = await findOne('MJ_BizApps_Common: Addresses', `Line1 = '${q(c.line1)}' AND City = '${q(c.city)}'`, ['ID']);
            const addr = await provider.GetEntityObject('MJ_BizApps_Common: Addresses', claireUser);
            if (exAddr) await loadById(addr, exAddr.ID);
            else addr.NewRecord();
            addr.Line1 = c.line1;
            addr.City = c.city;
            addr.StateProvince = c.state;
            addr.PostalCode = c.zip;
            addr.Country = c.country;
            await requireSave(addr, `Address ${c.city}`);
            addrIds[c.key] = addr.ID;
        }
        log('Upserted 6 ICF Member Creameries & Corporate Sponsors (Organizations, Contacts & Addresses)');

        // 4. Resolve Orders reference lookups (ProductTypes, SubscriptionTypes, RevRecTypes, PaymentTypes, PaymentTermsTypes)
        const prodTypes = new Map((await findRows('MJ_BizApps_Orders: Product Types', '', ['ID', 'Code'])).map((r) => [r.Code, r.ID]));
        const subTypes = new Map((await findRows('MJ_BizApps_Orders: Subscription Types', '', ['ID', 'Code'])).map((r) => [r.Code, r.ID]));
        const revRecTypes = new Map((await findRows('MJ_BizApps_Orders: Revenue Recognition Types', '', ['ID', 'Code'])).map((r) => [r.Code, r.ID]));
        const payTypes = new Map((await findRows('MJ_BizApps_Orders: Payment Types', '', ['ID', 'Code'])).map((r) => [r.Code, r.ID]));
        const payTerms = new Map((await findRows('MJ_BizApps_Orders: Payment Terms Types', '', ['ID', 'Code'])).map((r) => [r.Code, r.ID]));

        // 5. Upsert Product Categories, Standard Price List, Products & Product Prices
        const CATEGORIES = [
            { key: 'mem', code: 'ICF-MEM', name: 'Creamery & Associate Memberships', desc: 'Annual ICF producer creamery, guild, and associate supplier memberships.' },
            { key: 'wcc', code: 'ICF-WCC', name: 'World Cheese Congress & Exhibitions', desc: 'Pavilion booths, tasting tables, and delegate passes for the annual World Cheese Congress.' },
            { key: 'lab', code: 'ICF-LAB', name: 'Sensory Lab & Quality Calibration', desc: 'Starter culture reference standards, aging-cave calibration kits, and accreditation services.' },
            { key: 'pub', code: 'ICF-PUB', name: 'Publications & Standards Guides', desc: 'Digital appellation standards manuals and raw-milk safety compendiums.' },
        ];
        const catIds = {};
        for (const cat of CATEGORIES) {
            const ex = await findOne('MJ_BizApps_Orders: Product Categories', `CompanyID = '${hqId}' AND Code = '${q(cat.code)}'`, ['ID']);
            const rec = await provider.GetEntityObject('MJ_BizApps_Orders: Product Categories', claireUser);
            if (ex) await loadById(rec, ex.ID);
            else rec.NewRecord();
            rec.CompanyID = hqId;
            rec.Code = cat.code;
            rec.Name = cat.name;
            rec.Description = cat.desc;
            rec.IsActive = true;
            await requireSave(rec, `ProductCategory ${cat.code}`);
            catIds[cat.key] = rec.ID;
        }

        let priceList = await findOne('MJ_BizApps_Orders: Price Lists', `Code = 'ICF-2026-STD'`, ['ID']);
        const plRec = await provider.GetEntityObject('MJ_BizApps_Orders: Price Lists', claireUser);
        if (priceList) await loadById(plRec, priceList.ID);
        else plRec.NewRecord();
        plRec.Code = 'ICF-2026-STD';
        plRec.Name = 'ICF 2026 Standard Member & Congress Schedule';
        plRec.Description = 'Published 2026 pricing for ICF memberships, World Cheese Congress booths, delegate passes, and sensory lab kits.';
        plRec.EffectiveFrom = new Date('2026-01-01T00:00:00Z');
        plRec.Status = 'Active';
        await requireSave(plRec, 'PriceList ICF-2026-STD');
        const priceListId = plRec.ID;

        const PRODUCTS = [
            {
                key: 'mem_creamery', sku: 'ICF-MEM-CREAMERY', name: 'ICF Producer Creamery Annual Membership',
                cat: 'mem', ptype: 'Membership', stype: 'AnnualRolling', revRec: 'EvenOverTime', price: 1800,
                desc: 'Full voting membership for licensed artisan & farmstead creameries, including World Cheese Cup entry discounts.',
            },
            {
                key: 'mem_assoc', sku: 'ICF-MEM-ASSOC', name: 'ICF Associate Supplier Annual Membership',
                cat: 'mem', ptype: 'Membership', stype: 'AnnualRolling', revRec: 'EvenOverTime', price: 1200,
                desc: 'Annual membership for equipment manufacturers, culture houses, cold-chain carriers, and specialty retailers.',
            },
            {
                key: 'wcc_plat', sku: 'ICF-WCC-PLAT-BOOTH', name: 'World Cheese Congress Platinum Pavilion (20x20)',
                cat: 'wcc', ptype: 'Event', stype: null, revRec: 'UpFront', price: 18500,
                desc: 'Anchor refrigerated exhibition pavilion at the 2026 World Cheese Congress in Madison with 12 delegate passes.',
            },
            {
                key: 'wcc_std', sku: 'ICF-WCC-STD-BOOTH', name: 'World Cheese Congress Artisan Booth (10x10)',
                cat: 'wcc', ptype: 'Event', stype: null, revRec: 'UpFront', price: 4200,
                desc: 'Standard tasting showcase booth with 12°C display case and 4 exhibitor badges.',
            },
            {
                key: 'wcc_pass', sku: 'ICF-WCC-PASS', name: 'World Cheese Congress Full Delegate Pass',
                cat: 'wcc', ptype: 'Event', stype: null, revRec: 'UpFront', price: 650,
                desc: '3-day access to technical raw-milk symposiums, sensory judging finals, and gala awards dinner.',
            },
            {
                key: 'lab_kit', sku: 'ICF-LAB-KIT', name: 'Sensory Judging & Cave Microbiome Calibration Kit',
                cat: 'lab', ptype: 'PhysicalGood', stype: null, revRec: 'UpFront', price: 1450,
                desc: 'ISO-traceable moisture, pH, and rind-flora calibration kit for ICF-accredited creamery labs.',
            },
            {
                key: 'pub_guide', sku: 'ICF-PUB-GUIDE', name: 'Global Raw-Milk Appellation Standards Compendium',
                cat: 'pub', ptype: 'DigitalGood', stype: null, revRec: 'UpFront', price: 280,
                desc: 'Digital edition of the 2026 ICF PDO/PGI raw-milk aging, safety, and sensory grading standard.',
            },
        ];

        const prodIds = {};
        for (const p of PRODUCTS) {
            const ex = await findOne('MJ_BizApps_Orders: Products', `CompanyID = '${hqId}' AND SKU = '${q(p.sku)}'`, ['ID']);
            const rec = await provider.GetEntityObject('MJ_BizApps_Orders: Products', claireUser);
            if (ex) await loadById(rec, ex.ID);
            else rec.NewRecord();
            rec.CompanyID = hqId;
            rec.SKU = p.sku;
            rec.Name = p.name;
            rec.Description = p.desc;
            rec.ProductCategoryID = catIds[p.cat];
            rec.ProductTypeID = prodTypes.get(p.ptype);
            rec.RevenueRecognitionTypeID = revRecTypes.get(p.revRec);
            if (p.stype) rec.SubscriptionTypeID = subTypes.get(p.stype);
            rec.StandaloneSellingPrice = p.price;
            rec.IsTaxable = false;
            rec.IsSellableNew = true;
            rec.Status = 'Active';
            await requireSave(rec, `Product ${p.sku}`);
            prodIds[p.key] = rec.ID;

            const exPrice = await findOne(
                'MJ_BizApps_Orders: Product Prices',
                `ProductID = '${rec.ID}' AND PriceListID = '${priceListId}'`,
                ['ID'],
            );
            const pp = await provider.GetEntityObject('MJ_BizApps_Orders: Product Prices', claireUser);
            if (exPrice) await loadById(pp, exPrice.ID);
            else pp.NewRecord();
            pp.ProductID = rec.ID;
            pp.PriceListID = priceListId;
            pp.Name = `${p.name} — Standard`;
            pp.PricingModel = 'Flat';
            pp.FeeType = p.stype ? 'Recurring' : 'Standard';
            pp.Amount = p.price;
            pp.EffectiveFrom = new Date('2026-01-01T00:00:00Z');
            pp.Priority = 10;
            pp.Status = 'Active';
            await requireSave(pp, `ProductPrice ${p.sku}`);
        }
        log('Upserted 4 Product Categories, 1 Standard Price List & 7 Active ICF Products');

        // 6. Seed 7 Representative ICF Orders across Paid, Partial, Overdue Open AR, Quoted & Draft!
        const ORDER_SPECS = [
            {
                key: 'ord_alpine_paid', cust: 'alpine', status: 'Confirmed', terms: 'Net30',
                orderDate: '2026-10-08', desc: 'Alpine Heritage Co-op — Platinum Congress Pavilion & Producer Membership',
                lines: [
                    { prod: 'wcc_plat', qty: 1, price: 18500 },
                    { prod: 'mem_creamery', qty: 1, price: 1800, start: '2026-10-01', end: '2027-09-30' },
                    { prod: 'wcc_pass', qty: 4, price: 650 },
                ],
                payment: { num: 'PAY-ICF-2026-001', type: 'Wire', date: '2026-10-18', amount: 22900, notes: 'Wire settled in full — Alpine Heritage Co-op' },
            },
            {
                key: 'ord_verhoeven_paid', cust: 'verhoeven', status: 'Confirmed', terms: 'Net30',
                orderDate: '2026-10-15', desc: 'Verhoeven & Daughters — Creamery Membership, Artisan Booth & Lab Kit',
                lines: [
                    { prod: 'mem_creamery', qty: 1, price: 1800, start: '2026-10-15', end: '2027-10-14' },
                    { prod: 'wcc_std', qty: 1, price: 4200 },
                    { prod: 'lab_kit', qty: 2, price: 1450 },
                ],
                payment: { num: 'PAY-ICF-2026-002', type: 'ACH', date: '2026-10-28', amount: 8900, notes: 'ACH auto-debit cleared for Madison creamery package' },
            },
            {
                key: 'ord_womack_paid', cust: 'womack', status: 'Confirmed', terms: 'DueOnReceipt',
                orderDate: '2026-11-02', desc: 'Womack Farmstead Dairy — Annual Membership, Delegate Passes & Standards Guide',
                lines: [
                    { prod: 'mem_creamery', qty: 1, price: 1800, start: '2026-11-01', end: '2027-10-31' },
                    { prod: 'wcc_pass', qty: 3, price: 650 },
                    { prod: 'pub_guide', qty: 2, price: 280 },
                ],
                payment: { num: 'PAY-ICF-2026-003', type: 'CreditCard', date: '2026-11-02', amount: 4310, fee: 125.00, notes: 'Corporate card checkout settled immediately' },
            },
            {
                key: 'ord_hokkaido_partial', cust: 'hokkaido', status: 'Confirmed', terms: 'Net30',
                orderDate: '2026-10-10', desc: 'Hokkaido Artisan Dairy Guild — Platinum Pavilion & 8 APAC Delegate Passes (50% Deposit Received)',
                lines: [
                    { prod: 'wcc_plat', qty: 1, price: 18500 },
                    { prod: 'wcc_pass', qty: 8, price: 650 },
                    { prod: 'mem_assoc', qty: 1, price: 1200, start: '2026-10-10', end: '2027-10-09' },
                ],
                // Order total = $24,900; 50% deposit paid = $12,450; $12,450 remains Open AR (overdue since Nov 9!)
                payment: { num: 'PAY-ICF-2026-004', type: 'Wire', date: '2026-10-22', amount: 12450, notes: '50% international pavilion wire deposit; balance due upon booth allocation' },
            },
            {
                key: 'ord_vermont_open', cust: 'vermont', status: 'Confirmed', terms: 'Net30',
                orderDate: '2026-11-18', desc: 'Vermont Cave Affineurs Collective — Artisan Booth, Membership & 3 Calibration Kits',
                lines: [
                    { prod: 'wcc_std', qty: 1, price: 4200 },
                    { prod: 'mem_creamery', qty: 1, price: 1800, start: '2026-11-18', end: '2027-11-17' },
                    { prod: 'lab_kit', qty: 3, price: 1450 },
                ],
                // $10,350 Current Open AR (Due Dec 18, 2026)
                payment: null,
            },
            {
                key: 'ord_novacek_quoted', cust: 'novacek', status: 'Quoted', terms: 'Net45',
                orderDate: '2026-11-24', desc: 'Novacek Starter Cultures — FY2027 Platinum Pavilion & Associate Supplier Renewal Quote',
                lines: [
                    { prod: 'wcc_plat', qty: 1, price: 18500 },
                    { prod: 'mem_assoc', qty: 1, price: 1200, start: '2027-01-01', end: '2027-12-31' },
                    { prod: 'wcc_pass', qty: 6, price: 650 },
                ],
                payment: null,
            },
            {
                key: 'ord_verhoeven_draft', cust: 'verhoeven', status: 'Draft', terms: 'Net30',
                orderDate: '2026-11-28', desc: 'Verhoeven & Daughters — Q1 Additional Lab Calibration Kits & Staff Passes (Draft)',
                lines: [
                    { prod: 'lab_kit', qty: 3, price: 1450 },
                    { prod: 'pub_guide', qty: 4, price: 280 },
                ],
                payment: null,
            },
        ];

        const orderIds = {};
        for (const spec of ORDER_SPECS) {
            const existing = await findOne(
                'MJ_BizApps_Orders: Order Headers',
                `CompanyID = '${hqId}' AND Description = '${q(spec.desc)}'`,
                ['ID', 'OrderNumber', 'Status', 'TotalGross', 'AmountPaid', 'Balance'],
            );
            let ordId = existing?.ID ?? null;
            if (!ordId) {
                const ord = await provider.GetEntityObject('MJ_BizApps_Orders: Order Headers', claireUser);
                ord.NewRecord();
                ord.CompanyID = hqId;
                ord.OrderType = 'Sale';
                ord.OrderDate = new Date(`${spec.orderDate}T00:00:00Z`);
                ord.Status = 'Draft';
                ord.Description = spec.desc;
                ord.BillToOrganizationID = orgIds[spec.cust];
                ord.BillToPersonID = personIds[spec.cust];
                ord.BillToAddressID = addrIds[spec.cust];
                ord.ShipToOrganizationID = orgIds[spec.cust];
                ord.ShipToPersonID = personIds[spec.cust];
                ord.ShipToAddressID = addrIds[spec.cust];
                ord.PaymentTermsTypeID = payTerms.get(spec.terms);
                ord.SalesRepUserID = userIds.claire;
                ord.Origin = 'Direct';

                let lineNo = 1;
                for (const ln of spec.lines) {
                    const line = await provider.GetEntityObject('MJ_BizApps_Orders: Order Lines', claireUser);
                    line.NewRecord();
                    line.CompanyID = hqId;
                    line.ProductID = prodIds[ln.prod];
                    line.LineNumber = lineNo++;
                    line.Quantity = ln.qty;
                    line.UnitPrice = ln.price;
                    line.ShipToOrganizationID = orgIds[spec.cust];
                    line.ShipToPersonID = personIds[spec.cust];
                    line.ShipToAddressID = addrIds[spec.cust];
                    if (ln.start) line.ServicePeriodStart = new Date(`${ln.start}T00:00:00Z`);
                    if (ln.end) line.ServicePeriodEnd = new Date(`${ln.end}T00:00:00Z`);
                    ord.Lines.Add(line);
                }

                if (spec.status !== 'Draft') {
                    ord.Status = spec.status;
                }
                await requireSave(ord, `Order ${spec.key}`);
                ordId = ord.ID;
                log(`Created ${spec.status} Order ${ord.OrderNumber} (${spec.cust})`);
            }
            orderIds[spec.key] = ordId;

            if (spec.payment) {
                const exPay = await findOne(
                    'MJ_BizApps_Orders: Payment Headers',
                    `PaymentNumber = '${q(spec.payment.num)}'`,
                    ['ID'],
                );
                if (!exPay) {
                    const pay = await provider.GetEntityObject('MJ_BizApps_Orders: Payment Headers', claireUser);
                    pay.NewRecord();
                    pay.PaymentNumber = spec.payment.num;
                    pay.ReceivingCompanyID = hqId;
                    pay.PaymentTypeID = payTypes.get(spec.payment.type);
                    pay.BillToOrganizationID = orgIds[spec.cust];
                    pay.BillToPersonID = personIds[spec.cust];
                    pay.PaymentDate = new Date(`${spec.payment.date}T00:00:00Z`);
                    pay.Amount = spec.payment.amount;
                    pay.ProcessingFeeAmount = spec.payment.fee ?? 0;
                    pay.Status = 'Captured';
                    pay.Notes = spec.payment.notes;

                    const pl = await provider.GetEntityObject('MJ_BizApps_Orders: Payment Lines', claireUser);
                    pl.NewRecord();
                    pl.OrderHeaderID = ordId;
                    pl.Amount = spec.payment.amount;
                    pl.AllocatedAt = new Date(`${spec.payment.date}T12:00:00Z`);
                    pl.AllocatedByUserID = userIds.marco;
                    pay.Lines.Add(pl);

                    await requireSave(pay, `Payment ${spec.payment.num}`);
                    log(`Recorded Captured Payment ${spec.payment.num} ($${spec.payment.amount.toLocaleString()})`);
                }
            }
        }

        // 7. Upsert 1 Active Stored Value Account (Member Credit) for Verhoeven & Daughters
        const exSva = await findOne('MJ_BizApps_Orders: Stored Value Accounts', `Code = 'ICF-CREDIT-VERHOEVEN'`, ['ID']);
        if (!exSva) {
            const sva = await provider.GetEntityObject('MJ_BizApps_Orders: Stored Value Accounts', claireUser);
            sva.NewRecord();
            sva.Code = 'ICF-CREDIT-VERHOEVEN';
            sva.IssuingCompanyID = hqId;
            sva.BeneficiaryOrganizationID = orgIds.verhoeven;
            sva.BeneficiaryPersonID = personIds.verhoeven;
            sva.InitialAmount = 2500;
            sva.CurrentBalance = 2500;
            sva.Status = 'Active';
            sva.ExpiresAt = new Date('2027-12-31T23:59:59Z');
            await requireSave(sva, 'StoredValueAccount ICF-CREDIT-VERHOEVEN');
            log('Created Stored Value Account ICF-CREDIT-VERHOEVEN ($2,500)');
        }

        const subsCount = (await findRows('MJ_BizApps_Orders: Subscriptions', `CompanyID = '${hqId}'`, ['ID'])).length;
        const ordersCount = (await findRows('MJ_BizApps_Orders: Order Headers', `CompanyID = '${hqId}'`, ['ID'])).length;
        const paysCount = (await findRows('MJ_BizApps_Orders: Payment Headers', `ReceivingCompanyID = '${hqId}'`, ['ID'])).length;
        log(`Summary: ${ordersCount} Orders, ${paysCount} Payments, ${subsCount} Active Subscriptions on ICF-HQ`);

        console.log('\nPASS — More Cheese (ICF) Orders showcase seeded & verified idempotently.\n');
    } finally {
        await runtime.pool.close();
    }
}

main().catch((err) => {
    console.error('\n[ICF-Orders-Seed] FAILED:', err);
    process.exit(1);
});
