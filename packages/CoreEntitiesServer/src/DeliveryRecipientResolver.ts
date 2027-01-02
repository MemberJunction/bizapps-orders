/**
 * Reading who an order's document should go to.
 *
 * THE ORDER ALREADY ANSWERS THIS, and that is the whole design. `BillToOrganizationID` and
 * `BillToPersonID` are not incidental references — they are somebody's recorded decision about who is
 * being billed for this order, made when the order was taken. So the billing contacts are the email
 * addresses of exactly those parties, and nothing else on the customer record is eligible. There is no
 * search for "an address we hold for this company", because that search is how an invoice reaches a
 * general enquiries inbox or a former employee, and neither failure is visible from the sending side.
 *
 * BOTH ARE RETURNED WHEN BOTH EXIST. An order billed to a person AT an organisation names both, and
 * both are legitimately expecting the bill — the person because it is addressed to them, the
 * organisation because its accounts-payable address is where invoices are processed. Choosing one
 * would be this module inventing a policy the order did not express; `DeliveryBehavior` de-duplicates
 * them if they turn out to be the same address.
 *
 * WHY NOT ON `InvoicePartyFacts.Email`. That field exists on the rendered document and is deliberately
 * left null by the builder: it is there so a TEMPLATE can print a contact address, which is a
 * presentation concern and may legitimately be a different address from the one the bill is sent to.
 * Wiring delivery to it would couple where a document goes to what it prints.
 *
 * CONNECTS TO:
 *   PURE:  ./DeliveryBehavior.ts — which of these are eligible, and de-duplication
 *   DOC:   plans/archive/bizapps-orders-master.md §4.4, D65
 */
import { RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import type { DeliveryContact } from './DeliveryBehavior.js';
import { EXTERNAL_INVOICE_ENTITY } from './entity-names.js';
import { FindInvoiceRailProviderID } from './InvoiceRailResolver.js';
import { RequireUUID } from './sql-guards.js';

const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const PERSON_ENTITY = 'MJ_BizApps_Common: People';
const ORGANIZATION_ENTITY = 'MJ_BizApps_Common: Organizations';

/** The bill-to parties an order names. */
interface BillToRow {
    BillToPersonID: string | null;
    BillToOrganizationID: string | null;
    Status: string;
}

/**
 * The contacts an order's document may be delivered to.
 *
 * Returns an EMPTY LIST rather than throwing when nothing is recorded. "Nobody to send to" is a
 * decision `DecideDelivery` makes and reports with a reason a person can act on; a throw here would
 * turn it into a stack trace in a workflow log.
 */
export async function LoadOrderDeliveryContacts(
    orderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<DeliveryContact[]> {
    const rv = new RunView(provider as unknown as IRunViewProvider);

    const orderResult = await rv.RunView<BillToRow>(
        {
            EntityName: ORDER_HEADER_ENTITY,
            ExtraFilter: `ID='${orderID}'`,
            Fields: ['BillToPersonID', 'BillToOrganizationID', 'Status'],
            ResultType: 'simple',
        },
        user,
    );

    const order = orderResult?.Results?.[0];
    if (!order) return [];

    // ONE BATCHED PAIR, not two sequential reads — and both are issued even when only one id is set,
    // because a RunViews with an impossible filter costs less than the branching needed to avoid it
    // and keeps the result positions fixed.
    const [people, organizations] = await rv.RunViews(
        [
            {
                EntityName: PERSON_ENTITY,
                ExtraFilter: order.BillToPersonID ? `ID='${order.BillToPersonID}'` : '1=0',
                Fields: ['ID', 'Email', 'FirstName', 'LastName'],
                ResultType: 'simple',
            },
            {
                EntityName: ORGANIZATION_ENTITY,
                ExtraFilter: order.BillToOrganizationID ? `ID='${order.BillToOrganizationID}'` : '1=0',
                Fields: ['ID', 'Email', 'Name'],
                ResultType: 'simple',
            },
        ],
        user,
    );

    const contacts: DeliveryContact[] = [];

    const person = (people?.Results ?? [])[0] as { Email?: string | null; FirstName?: string | null; LastName?: string | null } | undefined;
    if (person?.Email) {
        contacts.push({
            Address: person.Email,
            FullName: [person.FirstName, person.LastName].filter(Boolean).join(' ') || null,
            // 'Billing' because the ORDER named them as the bill-to party. This is not a guess about a
            // general-purpose contact; it is the decision the order already records.
            Purpose: 'Billing',
        });
    }

    const organization = (organizations?.Results ?? [])[0] as { Email?: string | null; Name?: string | null } | undefined;
    if (organization?.Email) {
        contacts.push({ Address: organization.Email, FullName: organization.Name ?? null, Purpose: 'Billing' });
    }

    return contacts;
}

/** Header facts the document-delivery decision needs (status + free-order flags). */
export interface OrderDeliveryHeader {
    Status: string | null;
    IsFreeOrder: boolean;
    FreeOrderReason: string | null;
}

/** The order's status and free-order facts, for the deliverability and concession-gate decisions. */
export async function LoadOrderDeliveryHeader(
    orderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrderDeliveryHeader> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const result = await rv.RunView<{ Status: string; IsFreeOrder?: boolean | number | null; FreeOrderReason?: string | null }>(
        {
            EntityName: ORDER_HEADER_ENTITY,
            ExtraFilter: `ID='${orderID}'`,
            Fields: ['Status', 'IsFreeOrder', 'FreeOrderReason'],
            ResultType: 'simple',
        },
        user,
    );
    const row = result?.Results?.[0];
    return {
        Status: row?.Status ?? null,
        IsFreeOrder: row?.IsFreeOrder === true || row?.IsFreeOrder === 1,
        FreeOrderReason: row?.FreeOrderReason ?? null,
    };
}

/** The order's status, for the deliverability decision. Null when the order does not exist. */
export async function LoadOrderStatus(
    orderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    return (await LoadOrderDeliveryHeader(orderID, provider, user)).Status;
}

/**
 * Whether a (order, selling company) unit is invoiced through an external rail — a live
 * `ExternalInvoice` row, or an active rail on the company (design D-B11: the second condition is what
 * prevents a double send in the window between confirm and the sweep). Absent tables or a missing
 * company read as false, so a database that predates the rail behaves exactly as before.
 */
export async function LoadExternallyInvoiced(
    orderID: string,
    companyID: string | null | undefined,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<boolean> {
    if (!companyID) return false;
    const rv = new RunView(provider as unknown as IRunViewProvider);
    if (await FindInvoiceRailProviderID(companyID, provider, user)) return true;
    if (!provider.EntityByName(EXTERNAL_INVOICE_ENTITY)) return false;
    const live = await rv.RunView<{ ID: string }>(
        {
            EntityName: EXTERNAL_INVOICE_ENTITY,
            ExtraFilter: `OrderHeaderID='${RequireUUID(orderID, 'OrderHeaderID')}' AND CompanyID='${RequireUUID(companyID, 'CompanyID')}' AND Status IN ('Sending','Sent')`,
            Fields: ['ID'],
            ResultType: 'simple',
        },
        user,
    );
    return (live.Results?.length ?? 0) > 0;
}
