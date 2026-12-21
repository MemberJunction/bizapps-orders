/**
 * Who decides a concession its requester would otherwise approve themselves (bc-aidp-next-golive#320).
 *
 * Shared by both tiers: the server routes and enforces with it (`ConcessionApprovalTask`,
 * `OrderConcessionEntityServer`), and the order form shows Approve / Decline to the people it names
 * (golive #511). Each tier brings its own reads and its own copy of the setting: the server's
 * `OrdersSettings` and the browser's `ApplicationSettingEngine`.
 *
 * @module @mj-biz-apps/orders-entities
 */
import { RunView, type IMetadataProvider, type IRunViewProvider, type RunViewParams, type UserInfo } from '@memberjunction/core';
import { EscapeSQLString, UUIDsEqual } from '@memberjunction/global';
import { RequireUUID, RequireUUIDs } from '../sql-guards.js';

const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const USER_ENTITY = 'MJ: Users';
const USER_ROLE_ENTITY = 'MJ: User Roles';
const ROLE_ENTITY = 'MJ: Roles';
const COMPANY_PROFILE_ENTITY = 'MJ_BizApps_Accounting: Accounting Company Profiles';

/** The Orders application setting that names the escalation's targets, comma-separated and in order. */
export const CONCESSION_SELF_APPROVAL_ESCALATION_SETTING = 'ConcessionSelfApprovalEscalation';

/** The `ConcessionSelfApprovalEscalation` target that names the order company's `ApprovalCFOUserID`. */
export const COMPANY_CFO_ESCALATION = 'CompanyCFO';

/** What one escalation target resolved to: its active users, or why it named none. */
export interface EscalationCandidate {
    Target: string;
    UserIDs: string[];
    /** Why the target named no one (a role that does not exist, a company with no CFO approver). */
    Problem?: string;
}

/** Who decides a self-requested concession, or why no one can. */
export type SelfApprovalEscalationResult = { Target: string; UserIDs: string[] } | { Refusal: string };

/** The reads the escalation needs, supplied by the tier that asks. Each throws when it fails. */
export interface EscalationReads {
    Rows<T>(params: RunViewParams): Promise<T[]>;
    HasEntity(entityName: string): boolean;
    UserHoldsRole(roleID: string, userID: string): Promise<boolean>;
}

/** {@link EscalationReads} as `user`, through `provider`. */
export function EscalationReadsFor(provider: IMetadataProvider, user: UserInfo): EscalationReads {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const Rows = async <T>(params: RunViewParams): Promise<T[]> => {
        const res = await rv.RunView<T>({ ...params, BypassCache: true }, user);
        if (!res?.Success) throw new Error(`Reading ${params.EntityName} failed: ${res?.ErrorMessage}`);
        return res.Results ?? [];
    };
    return {
        Rows,
        HasEntity: (name) => !!provider.EntityByName(name),
        // Not the pricing engine's `UserHoldsRole`, which answers "no" when the read fails.
        async UserHoldsRole(roleID, userID) {
            const rows = await Rows<{ ID: string }>({
                EntityName: USER_ROLE_ENTITY,
                ExtraFilter: `UserID = '${RequireUUID(userID, 'UserID')}' AND RoleID = '${RequireUUID(roleID, 'RoleID')}'`,
                Fields: ['ID'],
                MaxRows: 1,
                ResultType: 'simple',
            });
            return rows.length > 0;
        },
    };
}

/**
 * The first target that names an active user other than the requester, with those users; never the requester.
 * When none does, a refusal saying what each target came to, so the setting or the role can be fixed.
 */
export function ChooseEscalationApprovers(
    requesterUserID: string,
    candidates: readonly EscalationCandidate[],
): SelfApprovalEscalationResult {
    for (const c of candidates) {
        const others: string[] = [];
        for (const id of c.UserIDs) {
            if (!UUIDsEqual(id, requesterUserID) && !others.some((o) => UUIDsEqual(o, id))) others.push(id);
        }
        if (others.length > 0) return { Target: c.Target, UserIDs: others };
    }
    const tried = candidates
        .map((c) => `'${c.Target}' (${c.Problem ?? (c.UserIDs.length > 0 ? 'only the requester' : 'no active user')})`)
        .join(', ');
    return {
        Refusal:
            'This concession was requested by a holder of the role that approves it, so it goes to the next approver ' +
            `up (Orders setting ConcessionSelfApprovalEscalation), and no one other than the requester is there: ${tried}. ` +
            'Name an approver for it.',
    };
}

/**
 * Who decides a concession its requester would otherwise approve themselves: null when the escalation does not
 * apply (`targets` is empty, or the requester does not hold `roleID`), else the users of the first target that
 * names someone other than the requester, or a refusal when none does.
 */
export async function ResolveSelfApprovalEscalation(
    roleID: string,
    targets: readonly string[],
    concession: { OrderHeaderID: string; RequestedByUserID: string },
    reads: EscalationReads,
): Promise<SelfApprovalEscalationResult | null> {
    if (targets.length === 0) return null;
    if (!(await reads.UserHoldsRole(RequireUUID(roleID, 'RoleID'), RequireUUID(concession.RequestedByUserID, 'UserID')))) {
        return null;
    }
    const candidates: EscalationCandidate[] = [];
    for (const target of targets) {
        const candidate = target.toLowerCase() === COMPANY_CFO_ESCALATION.toLowerCase()
            ? await companyCFOCandidate(target, concession.OrderHeaderID, reads)
            : await roleCandidate(target, reads);
        candidates.push(candidate);
        // Stop at the first that names someone else: later targets are not read.
        if (candidate.UserIDs.some((id) => !UUIDsEqual(id, concession.RequestedByUserID))) break;
    }
    return ChooseEscalationApprovers(concession.RequestedByUserID, candidates);
}

/** The order company's active `ApprovalCFOUserID`, as an access override resolves it. */
async function companyCFOCandidate(target: string, orderHeaderID: string, reads: EscalationReads): Promise<EscalationCandidate> {
    if (!reads.HasEntity(COMPANY_PROFILE_ENTITY)) {
        return { Target: target, UserIDs: [], Problem: 'the accounting app is not installed' };
    }
    const order = (await reads.Rows<{ CompanyID: string | null }>({
        EntityName: ORDER_HEADER_ENTITY,
        ExtraFilter: `ID = '${RequireUUID(orderHeaderID, 'OrderHeaderID')}'`,
        Fields: ['CompanyID'],
        ResultType: 'simple',
    }))[0];
    if (!order?.CompanyID) return { Target: target, UserIDs: [], Problem: 'the order names no company' };
    // IS-A: the accounting profile shares its company's ID.
    const profile = (await reads.Rows<{ ApprovalCFOUserID: string | null }>({
        EntityName: COMPANY_PROFILE_ENTITY,
        ExtraFilter: `ID = '${RequireUUID(order.CompanyID, 'CompanyID')}'`,
        Fields: ['ApprovalCFOUserID'],
        ResultType: 'simple',
    }))[0];
    const named = profile?.ApprovalCFOUserID ?? null;
    if (!named) return { Target: target, UserIDs: [], Problem: "the order's company names no ApprovalCFOUserID" };
    const active = await reads.Rows<{ ID: string }>({
        EntityName: USER_ENTITY,
        ExtraFilter: `ID = '${RequireUUID(named, 'ApprovalCFOUserID')}' AND IsActive = 1`,
        Fields: ['ID'],
        ResultType: 'simple',
    });
    return active.length > 0
        ? { Target: target, UserIDs: [active[0].ID] }
        : { Target: target, UserIDs: [], Problem: "the company's ApprovalCFOUserID is not an active user" };
}

/** A role's active holders, by the role's name. */
async function roleCandidate(roleName: string, reads: EscalationReads): Promise<EscalationCandidate> {
    const role = (await reads.Rows<{ ID: string }>({
        EntityName: ROLE_ENTITY,
        ExtraFilter: `Name = '${EscapeSQLString(roleName)}'`,
        Fields: ['ID'],
        ResultType: 'simple',
    }))[0];
    if (!role) return { Target: roleName, UserIDs: [], Problem: 'no role has that name' };
    return { Target: roleName, UserIDs: await ReadActiveRoleHolderIDs(role.ID, reads) };
}

/** Every active user holding the role, by name order. */
export async function ReadActiveRoleHolderIDs(roleID: string, reads: EscalationReads): Promise<string[]> {
    const holders = await reads.Rows<{ UserID: string }>({
        EntityName: USER_ROLE_ENTITY,
        ExtraFilter: `RoleID = '${RequireUUID(roleID, 'RoleID')}'`,
        Fields: ['UserID'],
        ResultType: 'simple',
    });
    if (holders.length === 0) return [];
    const ids = RequireUUIDs(holders.map((h) => h.UserID), 'UserID');
    const active = await reads.Rows<{ ID: string }>({
        EntityName: USER_ENTITY,
        ExtraFilter: `IsActive = 1 AND ID IN (${ids.map((id) => `'${id}'`).join(', ')})`,
        Fields: ['ID'],
        OrderBy: 'Name',
        ResultType: 'simple',
    });
    return active.map((u) => u.ID);
}
