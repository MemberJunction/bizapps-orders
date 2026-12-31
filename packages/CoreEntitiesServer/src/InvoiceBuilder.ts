/**
 * @fileoverview Reading an order and everything that hangs off it, so {@link BuildDocuments} can
 * turn it into something you send a customer.
 *
 * THE SPLIT IS DELIBERATE. Every decision lives in `InvoiceBehavior` where it can be exercised with
 * a literal; this file only fetches. That is why the module has no arithmetic beyond the joins it
 * needs to shape the rows, and why the discount is derived over there rather than read here.
 *
 * IT READS AND NOTHING ELSE. There is no invoice record to write, and there must not be one — see
 * the header of `InvoiceBehavior`. A caller can render the same order a hundred times and the
 * hundred documents will be identical, because the order is the only state involved.
 *
 * THE FETCH IS FLAT, NOT PER-LINE. Charges, allocations, adjustments and payments each come back in
 * ONE view call for the whole order and are indexed in memory. A twenty-line order should not cost
 * eighty round trips, and the shape that produces eighty round trips is the shape that looks
 * perfectly readable.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */

import { RunView, type IMetadataProvider, type IRunViewProvider, type RunViewParams, type UserInfo } from '@memberjunction/core';

import {
    BuildAmountChangeCreditMemo,
    BuildDocuments,
    CanRender,
    type AmountChangeMemoFacts,
    type InvoiceAdjustmentFacts,
    type InvoiceChargeFacts,
    type InvoiceCreditFacts,
    type InvoiceRevisionFacts,
    type InvoiceDocument,
    type InvoiceInstalmentFacts,
    type InvoiceLineFacts,
    type InvoiceOrderFacts,
    type InvoicePartyFacts,
    type InvoicePaymentFacts,
} from './InvoiceBehavior.js';
import { INSTALMENT_LINE_ALLOCATION_ENTITY, ORDER_CONCESSION_ENTITY, ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from './entity-names.js';
import { RequireUUID } from './sql-guards.js';
import { IsFreeOrderFlag, LoadOrdersEngine, OrdersEngine, ParseAddressSnapshot, ToISODate, type OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';
import { CalendarDayOrToday } from './calendar-day.js';
import { RunViewsBatch } from './run-views-batch.js';

const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const ORDER_CHARGE_ENTITY = 'MJ_BizApps_Orders: Order Charges';
const ORDER_CHARGE_ALLOCATION_ENTITY = 'MJ_BizApps_Orders: Order Charge Allocations';
const ORDER_ADJUSTMENT_ENTITY = 'MJ_BizApps_Orders: Order Adjustments';
const ORDER_ADJUSTMENT_ALLOCATION_ENTITY = 'MJ_BizApps_Orders: Order Adjustment Allocations';
const PAYMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Payment Lines';
const PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';
const CHARGE_TYPE_ENTITY = 'MJ_BizApps_Orders: Charge Types';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
const PAYMENT_TERMS_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Terms Types';
const ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';
const ADDRESS_LINK_ENTITY = 'MJ_BizApps_Common: Address Links';
const SUBSCRIPTION_ENTITY = 'MJ_BizApps_Orders: Subscriptions';
const SUBSCRIPTION_TERM_ENTITY = 'MJ_BizApps_Orders: Subscription Terms';
const SUBSCRIPTION_EVENT_ENTITY = 'MJ_BizApps_Orders: Subscription Events';
const COMPANY_ENTITY = 'MJ: Companies';
/**
 * The selling company's accounting identity. It IS-A Company, so the row shares the company's ID —
 * which is why the issuer block can be fetched by company ID with no join.
 */
const ACCOUNTING_COMPANY_PROFILE_ENTITY = 'MJ_BizApps_Accounting: Accounting Company Profiles';

/** What a render attempt produced, or why it produced nothing. */
export interface InvoiceBuildResult {
    Success: boolean;
    /** Set on a refusal that has its own result code: a company named that issues no document for the order. */
    Code?: 'NOT_ORDER_COMPANY';
    Message?: string;
    Documents: InvoiceDocument[];
}

interface Row extends Record<string, unknown> {}

/** One view call, returning rows or an empty list — never a partial result presented as complete. */
async function view<T extends Row>(
    provider: IMetadataProvider,
    user: UserInfo,
    entityName: string,
    extraFilter: string,
    orderBy?: string,
): Promise<{ rows: T[]; error?: string }> {
    const result = await RunView.FromMetadataProvider(provider).RunView<T>(
        { EntityName: entityName, ExtraFilter: extraFilter, OrderBy: orderBy, ResultType: 'simple' },
        user,
    );
    if (!result.Success) return { rows: [], error: `${entityName}: ${result.ErrorMessage ?? 'unknown error'}` };
    return { rows: result.Results ?? [] };
}

interface ViewBatchSpec {
    EntityName: string;
    ExtraFilter: string;
    OrderBy?: string;
}

/**
 * Batch multiple independent view specs (some optionally skipped as `null`) into a single
 * `RunViewsBatch` call, preserving positional output slots.
 */
async function viewBatch(
    provider: IMetadataProvider,
    user: UserInfo,
    specs: ReadonlyArray<ViewBatchSpec | null>,
): Promise<Array<{ rows: Row[]; error?: string }>> {
    const activeParams: RunViewParams[] = [];
    const activeIndices: number[] = [];
    for (let i = 0; i < specs.length; i++) {
        const spec = specs[i];
        if (!spec) continue;
        activeIndices.push(i);
        activeParams.push({
            EntityName: spec.EntityName,
            ExtraFilter: spec.ExtraFilter,
            OrderBy: spec.OrderBy,
            ResultType: 'simple',
        });
    }
    const out: Array<{ rows: Row[]; error?: string }> = specs.map(() => ({ rows: [] }));
    if (!activeParams.length) return out;
    const results = await RunViewsBatch(provider as unknown as IRunViewProvider, activeParams, user);
    for (let j = 0; j < activeIndices.length; j++) {
        const idx = activeIndices[j];
        const spec = specs[idx] as ViewBatchSpec;
        const result = results[j];
        if (!result?.Success) {
            out[idx] = { rows: [], error: `${spec.EntityName}: ${result?.ErrorMessage ?? 'unknown error'}` };
        } else {
            out[idx] = { rows: (result.Results as Row[] | undefined) ?? [] };
        }
    }
    return out;
}

const str = (v: unknown): string | null => {
    if (v == null) return null;
    const s = String(v).trim();
    return s.length ? s : null;
};
const num = (v: unknown): number => Number(v ?? 0);

/**
 * Re-exported so this file's existing importers keep resolving it here.
 *
 * The implementation moved to `@mj-biz-apps/orders-entities` — it was correct in this file and
 * unreachable from Angular, which is why fifteen other sites went on hand-rolling
 * `String(cell).slice(0, 10)` and getting `'Thu Jul 30'`.
 */
export { ToISODate };

/** An SQL `IN` list of quoted UUIDs, or null when there is nothing to look up. */
function uuidList(ids: Iterable<string | null | undefined>, context: string): string | null {
    const unique = [...new Set([...ids].filter(Boolean) as string[])];
    if (!unique.length) return null;
    return unique.map((id) => `'${RequireUUID(id, context)}'`).join(',');
}

/** Postal lines for an address, skipping the parts that are not filled in. */
function addressLines(row: Row | OrderAddressSnapshot | undefined): string[] {
    if (!row) return [];
    const cityLine = [str(row.City), [str(row.StateProvince), str(row.PostalCode)].filter(Boolean).join(' ')]
        .filter(Boolean)
        .join(', ');
    return [str(row.Line1), str(row.Line2), str(row.Line3), cityLine || null, str(row.Country)].filter(Boolean) as string[];
}

/**
 * Read one order and produce its document: one, from the order's company (golive #311).
 *
 * @param orderHeaderID The order to render.
 * @param options `AsOf` drives only the days-until-due countdown; `OnlyCompanyID` must name the
 *   order's company (or, for an instalment of a pre-golive-#311 per-company schedule, that row's company).
 */
export async function BuildInvoiceDocuments(
    orderHeaderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
    options?: {
        AsOf?: string | null;
        OnlyCompanyID?: string | null;
        /**
         * Render one instalment of the order's schedule: that row's frozen number, due date and
         * balance. Omit for the whole order — the implicit single instalment.
         */
        PaymentScheduleID?: string | null;
    },
): Promise<InvoiceBuildResult> {
    const id = RequireUUID(orderHeaderID, 'OrderHeaderID');
    // A calendar day, from the business zone (#209). This drives the days-until-due countdown
    // against `DueDate`, a `date` column, so a UTC-day default made an evening invoice read one
    // day closer to due than it was.
    const asOf = ToISODate(await CalendarDayOrToday(options?.AsOf, provider, user)) as string;

    // Read first, because it decides which company's document this is.
    const instalmentResult = options?.PaymentScheduleID
        ? await readInstalment(provider, user, id, RequireUUID(options.PaymentScheduleID, 'PaymentScheduleID'))
        : { instalment: null, credited: 0 };
    if ('error' in instalmentResult) return { Success: false, Message: instalmentResult.error, Documents: [] };
    const instalment = instalmentResult.instalment;
    const onlyCompanyID = instalment?.CompanyID ?? options?.OnlyCompanyID ?? null;

    const header = await view<Row>(provider, user, ORDER_HEADER_ENTITY, `ID = '${id}'`);
    if (header.error) return { Success: false, Message: `Could not read the order — ${header.error}`, Documents: [] };
    if (!header.rows.length) return { Success: false, Message: `No order with ID ${id}.`, Documents: [] };

    const order = header.rows[0];
    const renderable = CanRender(String(order.Status));
    if (!renderable.OK) return { Success: false, Message: renderable.Reason, Documents: [] };

    const lineResult = await view<Row>(provider, user, ORDER_LINE_ENTITY, `OrderHeaderID = '${id}'`, 'LineNumber');
    if (lineResult.error) return { Success: false, Message: `Could not read the order lines — ${lineResult.error}`, Documents: [] };
    const lineRows = lineResult.rows;
    const lineIDs = uuidList(lineRows.map((l) => String(l.ID)), 'OrderLineID');

    // Everything below is batched into a single RunViews call alongside OrdersEngine warmup:
    // none of it depends on any of the rest.
    const productIDs = uuidList(lineRows.map((l) => l.ProductID as string | null), 'ProductID');
    const addressIDs = uuidList([order.BillToAddressID as string | null, order.ShipToAddressID as string | null], 'AddressID');
    const [[chargeResult, adjustmentResult, paymentLineResult, productResult, addressResult, concessionResult, revisionResult]] = await Promise.all([
        viewBatch(provider, user, [
            { EntityName: ORDER_CHARGE_ENTITY, ExtraFilter: `OrderHeaderID = '${id}'`, OrderBy: 'Sequence' },
            { EntityName: ORDER_ADJUSTMENT_ENTITY, ExtraFilter: `OrderHeaderID = '${id}'`, OrderBy: 'Sequence' },
            { EntityName: PAYMENT_LINE_ENTITY, ExtraFilter: `OrderHeaderID = '${id}'` },
            productIDs ? { EntityName: PRODUCT_ENTITY, ExtraFilter: `ID IN (${productIDs})` } : null,
            addressIDs ? { EntityName: ADDRESS_ENTITY, ExtraFilter: `ID IN (${addressIDs})` } : null,
            // Approved amount changes' credits (#684): what the order's balance already subtracts.
            {
                EntityName: ORDER_CONCESSION_ENTITY,
                ExtraFilter: `OrderHeaderID = '${id}' AND Status = 'Approved' AND (ScheduleReduction > 0 OR CreditMemoAmount > 0)`,
                OrderBy: 'DecidedAt',
            },
            // Approved changes to dates or terms that left the amount alone: the document's "Revised" section (golive #221).
            {
                EntityName: ORDER_CONCESSION_ENTITY,
                ExtraFilter: `OrderHeaderID = '${id}' AND Status = 'Approved' AND DeliveryForm IN ('Duration','Shift','Shorten','Terms')`,
                OrderBy: 'DecidedAt',
            },
        ]),
        // Terms and charge types come from the lookup cache instead of two of the round trips this
        // batch used to make — they are seeded reference data, and an invoice render read both.
        LoadOrdersEngine(provider, user),
    ]);

    const readError = [chargeResult, adjustmentResult, paymentLineResult, productResult, addressResult, concessionResult, revisionResult]
        .map((r) => r.error)
        .find(Boolean);
    if (readError) return { Success: false, Message: `Could not assemble the invoice — ${readError}`, Documents: [] };

    const chargeIDs = uuidList(chargeResult.rows.map((c) => String(c.ID)), 'OrderChargeID');
    const adjustmentIDs = uuidList(adjustmentResult.rows.map((a) => String(a.ID)), 'OrderAdjustmentID');
    const paymentHeaderIDs = uuidList(paymentLineResult.rows.map((p) => p.PaymentHeaderID as string | null), 'PaymentHeaderID');
    const companyIDs = uuidList([...lineRows.map((l) => l.CompanyID as string), order.CompanyID as string], 'CompanyID');
    const companyEntityID = provider.Entities?.find((e) => e.Name === COMPANY_ENTITY)?.ID;

    const [chargeAllocResult, adjustmentAllocResult, paymentHeaderResult, companyResult, profileResult, companyAddressResult] = await viewBatch(
        provider,
        user,
        [
            chargeIDs && lineIDs ? { EntityName: ORDER_CHARGE_ALLOCATION_ENTITY, ExtraFilter: `OrderChargeID IN (${chargeIDs})` } : null,
            adjustmentIDs ? { EntityName: ORDER_ADJUSTMENT_ALLOCATION_ENTITY, ExtraFilter: `OrderAdjustmentID IN (${adjustmentIDs})` } : null,
            paymentHeaderIDs ? { EntityName: PAYMENT_HEADER_ENTITY, ExtraFilter: `ID IN (${paymentHeaderIDs})` } : null,
            companyIDs ? { EntityName: COMPANY_ENTITY, ExtraFilter: `ID IN (${companyIDs})` } : null,
            // IS-A: the profile shares the company's ID, so this is a lookup and not a join. A company
            // with no accounting profile still issues an invoice — it just has no tax line to print.
            companyIDs ? { EntityName: ACCOUNTING_COMPANY_PROFILE_ENTITY, ExtraFilter: `ID IN (${companyIDs})` } : null,
            companyEntityID && companyIDs
                ? {
                      EntityName: ADDRESS_LINK_ENTITY,
                      ExtraFilter: `EntityID = '${RequireUUID(companyEntityID, 'Company entity ID')}' AND RecordID IN (${companyIDs})`,
                      OrderBy: 'IsPrimary DESC, Rank',
                  }
                : null,
        ],
    );

    const secondError = [chargeAllocResult, adjustmentAllocResult, paymentHeaderResult, companyResult, profileResult, companyAddressResult]
        .map((r) => r.error)
        .find(Boolean);
    if (secondError) return { Success: false, Message: `Could not assemble the invoice — ${secondError}`, Documents: [] };

    // The issuer addresses need a third trip because they are only knowable once the links are read.
    // It is skipped entirely when no company has an address on file, which is the common case until
    // somebody sets one up — an invoice with no remit-to address is worse-looking than one with, and
    // is still a correct invoice.
    const issuerAddressIDs = uuidList(companyAddressResult.rows.map((l) => l.AddressID as string | null), 'AddressID');
    const issuerAddressResult = issuerAddressIDs
        ? await view<Row>(provider, user, ADDRESS_ENTITY, `ID IN (${issuerAddressIDs})`)
        : { rows: [] as Row[] };

    // ── Index everything once ────────────────────────────────────────────────────────────────────

    const productByID = new Map(productResult.rows.map((p) => [String(p.ID), p]));
    const engine = OrdersEngine.Instance;
    const paymentHeaderByID = new Map(paymentHeaderResult.rows.map((p) => [String(p.ID), p]));
    const addressByID = new Map(addressResult.rows.map((a) => [String(a.ID), a]));
    const companyNames = new Map(companyResult.rows.map((c) => [String(c.ID), String(c.Name ?? '')]));

    const issuerAddressByID = new Map(issuerAddressResult.rows.map((a) => [String(a.ID), a]));
    // First link wins — the query is ordered primary-first, so a company with several addresses
    // prints the one somebody marked as the main office rather than whichever came back first.
    const issuerAddressByCompany = new Map<string, Row>();
    for (const link of companyAddressResult.rows) {
        const companyID = String(link.RecordID ?? '');
        if (issuerAddressByCompany.has(companyID)) continue;
        const address = issuerAddressByID.get(String(link.AddressID));
        if (address) issuerAddressByCompany.set(companyID, address);
    }

    const profileByID = new Map(profileResult.rows.map((p) => [String(p.ID), p]));
    const issuers = new Map(
        companyResult.rows.map((c) => {
            const companyID = String(c.ID);
            const profile = profileByID.get(companyID);
            return [
                companyID,
                {
                    CompanyID: companyID,
                    Name: String(c.Name ?? ''),
                    AddressLines: addressLines(issuerAddressByCompany.get(companyID)),
                    Email: null,
                    Phone: null,
                    Website: str(c.Website),
                    TaxID: str(profile?.FederalTaxID),
                    CurrencyCode: str(profile?.FunctionalCurrencyCode),
                },
            ] as const;
        }),
    );

    const allocationsByCharge = new Map<string, Array<{ OrderLineID: string; Amount: number }>>();
    for (const alloc of chargeAllocResult.rows) {
        const key = String(alloc.OrderChargeID);
        const bucket = allocationsByCharge.get(key) ?? [];
        bucket.push({ OrderLineID: String(alloc.OrderLineID), Amount: num(alloc.Amount) });
        allocationsByCharge.set(key, bucket);
    }

    const allocationsByAdjustment = new Map<string, Array<{ OrderLineID: string; Amount: number }>>();
    for (const alloc of adjustmentAllocResult.rows) {
        const key = String(alloc.OrderAdjustmentID);
        const bucket = allocationsByAdjustment.get(key) ?? [];
        bucket.push({ OrderLineID: String(alloc.OrderLineID), Amount: num(alloc.Amount) });
        allocationsByAdjustment.set(key, bucket);
    }

    // ── Shape the facts ──────────────────────────────────────────────────────────────────────────

    const terms = engine.PaymentTermsTypeByID(order.PaymentTermsTypeID as string | null);

    const orderFacts: InvoiceOrderFacts = {
        ID: String(order.ID),
        OrderNumber: String(order.OrderNumber ?? ''),
        OrderType: str(order.OrderType),
        OrderDate: ToISODate(order.OrderDate) ?? asOf,
        Status: String(order.Status ?? ''),
        CompanyID: String(order.CompanyID ?? ''),
        CompanyName: str(order.Company) ?? '',
        TotalGross: num(order.TotalGross),
        AmountPaid: num(order.AmountPaid),
        Balance: num(order.Balance),
        DueDate: ToISODate(order.DueDate),
        ExternalDocumentNumber: str(order.ExternalDocumentNumber),
        ReversesOrderHeaderID: str(order.ReversesOrderHeaderID),
        ReversesOrderNumber: str(order.ReversesOrderHeader),
        ReversalReason: str(order.ReversalReason),
        Description: str(order.Description),
        PaymentTermsName: str(order.PaymentTermsType),
        PaymentTermsNetDays: terms?.NetDays != null ? Number(terms.NetDays) : null,
        IsFreeOrder: IsFreeOrderFlag(order.IsFreeOrder as boolean | number | null),
        FreeOrderReason: str(order.FreeOrderReason),
    };

    const lines: InvoiceLineFacts[] = lineRows.map((l) => {
        const product = l.ProductID ? productByID.get(String(l.ProductID)) : undefined;
        return {
            ID: String(l.ID),
            LineNumber: Number(l.LineNumber ?? 0),
            ProductID: str(l.ProductID),
            // The line's own description wins over the product name: it is what somebody typed for
            // THIS sale, and on a bill the customer's words beat the catalogue's.
            ProductName: str(l.Product) ?? str(product?.Name) ?? 'Item',
            ProductSKU: str(product?.SKU),
            // A line's Description is an internal note for the people working the order, so no
            // document or rail line carries it. What the customer reads instead is InvoiceText.
            Description: null,
            InvoiceText: str(l.InvoiceText),
            CompanyID: String(l.CompanyID ?? orderFacts.CompanyID),
            CompanyName: str(l.Company) ?? '',
            Quantity: num(l.Quantity),
            UnitPrice: num(l.UnitPrice),
            ExtendedAmount: l.ExtendedAmount === null || l.ExtendedAmount === undefined ? null : num(l.ExtendedAmount),
            DiscountPct: num(l.DiscountPct),
            DiscountAmount: num(l.DiscountAmount),
            LineTotalNet: num(l.LineTotalNet),
            ChargeAmount: num(l.ChargeAmount),
            LineTax: num(l.LineTax),
            LineTotalGross: num(l.LineTotalGross),
            ServicePeriodStart: ToISODate(l.ServicePeriodStart),
            ServicePeriodEnd: ToISODate(l.ServicePeriodEnd),
            ParentOrderLineID: str(l.ParentOrderLineID),
            IsRollupParent: l.IsRollupParent === true || l.IsRollupParent === 1,
            ReversesOrderLineID: str(l.ReversesOrderLineID),
        };
    });

    const charges: InvoiceChargeFacts[] = chargeResult.rows.map((c) => {
        const type = engine.ChargeTypeByID(c.ChargeTypeID as string | null);
        return {
            ID: String(c.ID),
            Name: str(c.ChargeType) ?? str(type?.Name) ?? 'Charge',
            Category: str(type?.Category) ?? 'Surcharge',
            Amount: num(c.Amount),
            Rate: c.Rate == null ? null : Number(c.Rate),
            Sequence: Number(c.Sequence ?? 0),
            Allocations: allocationsByCharge.get(String(c.ID)) ?? [],
        };
    });

    const adjustments: InvoiceAdjustmentFacts[] = adjustmentResult.rows.map((a) => ({
        ID: String(a.ID),
        OrderLineID: str(a.OrderLineID),
        PromotionName: str(a.Promotion),
        PromotionCode: str(a.PromotionCode),
        Reason: str(a.Reason),
        Amount: num(a.Amount),
        Allocations: allocationsByAdjustment.get(String(a.ID)) ?? [],
    }));

    // Payment lines are grouped into one entry per payment: a cheque split across six order lines is
    // ONE payment on the document, not six.
    const paymentsByHeader = new Map<string, InvoicePaymentFacts>();
    for (const pl of paymentLineResult.rows) {
        const headerID = String(pl.PaymentHeaderID);
        const paymentHeader = paymentHeaderByID.get(headerID);
        const existing = paymentsByHeader.get(headerID) ?? {
            PaymentHeaderID: headerID,
            PaymentNumber: str(paymentHeader?.PaymentNumber) ?? str(pl.PaymentHeader) ?? '—',
            PaymentDate: ToISODate(paymentHeader?.PaymentDate) ?? asOf,
            PaymentTypeName: str(paymentHeader?.PaymentType),
            Amount: 0,
            Allocations: [] as Array<{ OrderLineID: string | null; Amount: number }>,
        };
        existing.Amount = Math.round((existing.Amount + num(pl.Amount) + Number.EPSILON) * 100) / 100;
        existing.Allocations.push({ OrderLineID: str(pl.OrderLineID), Amount: num(pl.Amount) });
        paymentsByHeader.set(headerID, existing);
    }
    // A reversed payment is not money the customer still has credit for. It is excluded here rather
    // than netted, so a refunded order shows the original balance again instead of a phantom credit.
    const payments = [...paymentsByHeader.values()].filter((p) => {
        const status = str(paymentHeaderByID.get(p.PaymentHeaderID)?.Status);
        return status !== 'Reversed' && status !== 'Failed' && status !== 'Voided';
    });

    // A confirmed order is invoiced to the address it was sold to, not wherever the customer's
    // Address row says they are now (golive #263). Orders with no snapshot — drafts, and orders
    // confirmed before snapshots existed — still read the live row.
    const billToAddress =
        ParseAddressSnapshot(str(order.BillToAddressSnapshot)) ??
        (order.BillToAddressID ? addressByID.get(String(order.BillToAddressID)) : undefined);
    const shipToAddress =
        ParseAddressSnapshot(str(order.ShipToAddressSnapshot)) ??
        (order.ShipToAddressID ? addressByID.get(String(order.ShipToAddressID)) : undefined);

    const billTo: InvoicePartyFacts = {
        Name: str(order.BillToOrganization) ?? str(order.BillToPerson),
        AttentionOf: str(order.BillToOrganization) ? str(order.BillToPerson) : null,
        AddressLines: addressLines(billToAddress),
        Email: null,
    };

    const shipTo: InvoicePartyFacts | null =
        order.ShipToAddressID && String(order.ShipToAddressID) !== String(order.BillToAddressID ?? '')
            ? {
                  Name: str(order.ShipToOrganization) ?? str(order.ShipToPerson) ?? billTo.Name,
                  AttentionOf: null,
                  AddressLines: addressLines(shipToAddress),
                  Email: null,
              }
            : null;

    const documents = BuildDocuments({
        Order: orderFacts,
        Lines: lines,
        Charges: charges,
        Adjustments: adjustments,
        Payments: payments,
        BillTo: billTo,
        ShipTo: shipTo,
        CompanyNames: companyNames,
        Issuers: issuers,
        AsOf: asOf,
        OnlyCompanyID: onlyCompanyID,
        Instalment: instalment ? withCredits(instalment, instalmentResult.credited, options?.PaymentScheduleID ?? null, concessionResult.rows) : null,
        Credits: instalment ? [] : [...OrderCredits(concessionResult.rows), ...ReturnScheduleCredits(lineRows, orderFacts.ReversesOrderNumber)],
        Revisions: revisionResult.rows.map(RevisionFacts),
    });

    if (onlyCompanyID && !documents.length) {
        return {
            Success: false,
            Code: 'NOT_ORDER_COMPANY',
            Message:
                `Order ${orderFacts.OrderNumber} is invoiced by its own company (${orderFacts.CompanyName || orderFacts.CompanyID}), ` +
                `not by company ${onlyCompanyID}: an order has one document, whatever company owns each product.`,
            Documents: [],
        };
    }

    return { Success: true, Documents: documents };
}

/** What an `AmountChanged` subscription event recorded about the change's credit memo. */
interface AmountChangedEventData {
    TermNumber?: number;
    OrderConcessionID?: string;
    PreviousAmount?: number;
    NewAmount?: number;
    EffectiveDate?: string;
    CreditMemo?: {
        DocumentNumber?: string | null;
        Amount?: number;
        Net?: number;
        Tax?: number;
        Applied?: Array<{ InstalmentID?: string | null; DocumentNumber?: string | null; Amount?: number }>;
        Refund?: number;
        OpenCredit?: number;
    } | null;
}

/**
 * Read an approved amount change and produce its credit memo's document (#684).
 *
 * The memo's figures are the ones its approval recorded on the `AmountChanged` subscription event, never
 * recomputed: the order may have changed since, and the customer's document must say what was credited then.
 * Everything else (issuer, parties, order number, terms) is the order's own document, read as it is rendered.
 *
 * @param orderConcessionID The approved amount change that issued the memo.
 * @param orderHeaderID When given, the concession must belong to this order.
 */
export async function BuildCreditMemoDocuments(
    orderConcessionID: string,
    provider: IMetadataProvider,
    user: UserInfo,
    options?: { AsOf?: string | null; OrderHeaderID?: string | null },
): Promise<InvoiceBuildResult> {
    const id = RequireUUID(orderConcessionID, 'OrderConcessionID');
    const concessions = await view<Row>(provider, user, ORDER_CONCESSION_ENTITY, `ID = '${id}'`);
    if (concessions.error) return { Success: false, Message: `Could not read the concession — ${concessions.error}`, Documents: [] };
    const concession = concessions.rows[0];
    if (!concession) return { Success: false, Message: `No concession with ID ${id}.`, Documents: [] };
    const orderHeaderID = String(concession.OrderHeaderID);
    if (options?.OrderHeaderID && orderHeaderID.toLowerCase() !== RequireUUID(options.OrderHeaderID, 'OrderHeaderID').toLowerCase()) {
        return { Success: false, Message: `Concession ${id} is not on order ${options.OrderHeaderID}.`, Documents: [] };
    }
    const number = str(concession.CreditMemoNumber);
    if (String(concession.Status) !== 'Approved' || !number) {
        return {
            Success: false,
            Message: `Concession ${id} issued no credit memo: only an approved amount change that needed one has a memo to send.`,
            Documents: [],
        };
    }

    const orderDocs = await BuildInvoiceDocuments(orderHeaderID, provider, user, { AsOf: options?.AsOf ?? null });
    if (!orderDocs.Success || !orderDocs.Documents.length) return orderDocs;
    const orderDocument = orderDocs.Documents[0];

    const [events, terms] = await viewBatch(provider, user, [
        {
            EntityName: SUBSCRIPTION_EVENT_ENTITY,
            ExtraFilter: `EventType = 'AmountChanged' AND RelatedOrderHeaderID = '${RequireUUID(orderHeaderID, 'OrderHeaderID')}'`,
        },
        {
            EntityName: SUBSCRIPTION_TERM_ENTITY,
            ExtraFilter: `ID = '${RequireUUID(String(concession.SubscriptionTermID), 'SubscriptionTermID')}'`,
        },
    ]);
    const readError = events.error ?? terms.error;
    if (readError) return { Success: false, Message: `Could not read the amount change — ${readError}`, Documents: [] };

    const recorded = events.rows
        .map((e) => ({ Event: e, Data: parseEventData(e.EventData) }))
        .find((e) => String(e.Data?.OrderConcessionID ?? '').toLowerCase() === id.toLowerCase());
    const memo = recorded?.Data?.CreditMemo;
    if (!recorded || !memo) {
        return { Success: false, Message: `Credit memo ${number} has no record of what it credited: its amount change logged no memo.`, Documents: [] };
    }
    const term = terms.rows[0];
    const subscriptions = term
        ? await view<Row>(provider, user, SUBSCRIPTION_ENTITY, `ID = '${RequireUUID(String(term.SubscriptionID), 'SubscriptionID')}'`)
        : { rows: [] as Row[] };
    const row = term ? findRow(orderDocument.Rows, String(term.OrderLineID)) : null;

    const facts: AmountChangeMemoFacts = {
        DocumentNumber: number,
        IssuedOn: ToISODate(recorded.Data?.EffectiveDate) ?? ToISODate(concession.DecidedAt) ?? orderDocument.OrderDate,
        Net: num(memo.Net),
        Tax: num(memo.Tax),
        Gross: num(memo.Amount),
        TermNumber: num(recorded.Data?.TermNumber ?? term?.TermNumber),
        SubscriptionNumber: str(subscriptions.rows[0]?.SubscriptionNumber),
        PreviousAmount: num(recorded.Data?.PreviousAmount),
        NewAmount: num(recorded.Data?.NewAmount),
        Applied: (memo.Applied ?? []).map((a) => ({ DocumentNumber: str(a.DocumentNumber), Amount: num(a.Amount) })),
        Refund: num(memo.Refund),
        OpenCredit: num(memo.OpenCredit),
        LineNumber: row?.LineNumber ?? 0,
        ProductName: row?.ProductName ?? 'Subscription',
        ProductSKU: row?.ProductSKU ?? null,
    };
    return { Success: true, Documents: [BuildAmountChangeCreditMemo(orderDocument, facts)] };
}

function parseEventData(raw: unknown): AmountChangedEventData | null {
    if (typeof raw !== 'string' || !raw.trim()) return null;
    try {
        return JSON.parse(raw) as AmountChangedEventData;
    } catch {
        return null;
    }
}

/** A printed row by its line, including a bundle's components. */
function findRow(rows: InvoiceDocument['Rows'], lineID: string): InvoiceDocument['Rows'][number] | null {
    for (const row of rows) {
        if (row.LineID.toLowerCase() === lineID.toLowerCase()) return row;
        const child = findRow(row.Children, lineID);
        if (child) return child;
    }
    return null;
}

/**
 * One schedule row as instalment facts, plus how many live instalments share its company — the
 * order's company for every schedule since golive #311 — which is what makes `2 of 4` printable and
 * the derived number correct when the row has no frozen one.
 */
async function readInstalment(
    provider: IMetadataProvider,
    user: UserInfo,
    orderHeaderID: string,
    scheduleID: string,
): Promise<{ instalment: InvoiceInstalmentFacts; credited: number } | { error: string }> {
    const allocationsSupported =
        !provider.Entities || provider.Entities.some((e) => e.Name === INSTALMENT_LINE_ALLOCATION_ENTITY);
    const [rows, allocRows] = await viewBatch(provider, user, [
        {
            EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
            ExtraFilter: `OrderHeaderID = '${orderHeaderID}' AND Status <> 'Canceled'`,
            OrderBy: 'InstallmentNumber',
        },
        allocationsSupported
            ? {
                  EntityName: INSTALMENT_LINE_ALLOCATION_ENTITY,
                  ExtraFilter: `OrderHeaderPaymentScheduleID = '${RequireUUID(scheduleID, 'PaymentScheduleID')}'`,
              }
            : null,
    ]);
    if (rows.error) return { error: `Could not read the payment schedule — ${rows.error}` };
    if (allocRows.error) return { error: `Could not read the installment's line allocations — ${allocRows.error}` };
    const row = rows.rows.find((r) => String(r.ID).toLowerCase() === scheduleID.toLowerCase());
    if (!row) return { error: `Installment ${scheduleID} is not on order ${orderHeaderID}, or has been cancelled.` };

    const companyID = String(row.CompanyID);
    const siblings = rows.rows.filter((r) => String(r.CompanyID).toLowerCase() === companyID.toLowerCase());
    const paid = num(row.AmountPaid);
    const allocations = allocRows.rows.map((a) => ({
        OrderLineID: String(a.OrderLineID),
        Amount: num(a.Amount),
        InvoiceText: str(a.InvoiceText),
    }));
    return {
        instalment: {
            CompanyID: companyID,
            InstallmentNumber: num(row.InstallmentNumber),
            InstallmentCount: siblings.length,
            DueDate: ToISODate(row.DueDate),
            Amount: num(row.Amount),
            AmountPaid: paid,
            DocumentNumber: str(row.DocumentNumber),
            InvoiceText: str(row.InvoiceText),
            ...(allocations.length > 0 ? { Allocations: allocations } : {}),
            Payments: paid !== 0 ? [{ Label: 'Paid on this installment', Amount: paid }] : [],
        },
        credited: num(row.AmountCredited),
    };
}

/**
 * An instalment with what credit memos took off it (#684), labelled with the memos that name it. A credit
 * no memo names, which should not happen, still prints, so what is due always matches the instalment's
 * balance.
 */
function withCredits(instalment: InvoiceInstalmentFacts, credited: number, scheduleID: string | null, concessions: Row[]): InvoiceInstalmentFacts {
    if (!credited || !scheduleID) return instalment;
    const memos = concessions
        .filter((c) => str(c.CreditMemoNumber) && String(c.AppliesToPaymentScheduleID ?? '').toLowerCase() === scheduleID.toLowerCase())
        .map((c) => String(c.CreditMemoNumber));
    const label = memos.length ? `Credit memo ${memos.join(', ')}` : 'Credited';
    return { ...instalment, AmountCredited: credited, Payments: [...instalment.Payments, { Label: label, Amount: credited }] };
}

/**
 * What a return against an instalment-billed order does not credit the customer (#661). A returning line that
 * booked a credit memo is owed back only that memo; the rest of its value came off the origin's instalments not
 * yet invoiced, so it was never billed. The order's balance counts the line at its memo, and this row makes the
 * document ask for the same: the line's gross (negative) plus its memo, against the credit due.
 */
export function ReturnScheduleCredits(lines: Array<Record<string, unknown>>, originOrderNumber: string | null): InvoiceCreditFacts[] {
    const taken = lines
        .filter((l) => l.ReversesOrderLineID && l.CreditMemoAmount !== null && l.CreditMemoAmount !== undefined)
        .reduce((sum, l) => sum + num(l.LineTotalGross) + num(l.CreditMemoAmount), 0);
    const amount = Math.round(taken * 100) / 100;
    if (amount === 0) return [];
    const label = originOrderNumber ? `Taken off the installments of ${originOrderNumber} not yet invoiced` : 'Taken off the installments not yet invoiced';
    return [{ Label: label, Amount: amount }];
}

/**
 * What approved amount changes took off the order as a whole (#684): each credit memo, and each reduction of
 * the instalments not yet invoiced. The order's balance subtracts the same two, so the whole-order document
 * asks for what the order's balance says.
 */
export function OrderCredits(concessions: Array<Record<string, unknown>>): InvoiceCreditFacts[] {
    const credits: InvoiceCreditFacts[] = [];
    for (const c of concessions) {
        const memo = num(c.CreditMemoAmount);
        if (memo > 0 && str(c.CreditMemoNumber)) credits.push({ Label: `Credit memo ${String(c.CreditMemoNumber)}`, Amount: memo });
        const reduced = num(c.ScheduleReduction);
        if (reduced > 0) credits.push({ Label: 'Lower amount on installments not yet invoiced', Amount: reduced });
    }
    return credits;
}

/** An approved date or terms concession, as the document's "Revised" section reads it (golive #221). */
export function RevisionFacts(row: Record<string, unknown>): InvoiceRevisionFacts {
    const day = (v: unknown): string | null => ToISODate(v) ?? null;
    return {
        DeliveryForm: String(row.DeliveryForm ?? ''),
        DecidedAt: day(row.DecidedAt) ?? '',
        PriorStartDate: day(row.PriorStartDate),
        PriorEndDate: day(row.PriorEndDate),
        NewStartDate: day(row.NewStartDate),
        NewEndDate: day(row.NewEndDate),
        PriorPaymentTerms: (row.PriorPaymentTermsType as string | null) ?? null,
        NewPaymentTerms: (row.NewPaymentTermsType as string | null) ?? null,
    };
}
