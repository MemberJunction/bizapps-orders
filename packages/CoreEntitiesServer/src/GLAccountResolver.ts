/**
 * GLAccountResolver — turns a (product, role) pair into a concrete GL account UUID.
 *
 * Accounting's `CreateJournalEntries` contract takes `GLAccountID`, never a role name, so the
 * role→account walk is the CALLER's job (plan D5). Accounting supplies only the per-record link
 * primitive — `AccountingEngineBase.ResolveLinkedAccount(entityId, recordId, role, asOfDate)` —
 * and this class implements the precedence over it:
 *
 *     Product  →  its ProductCategory  →  that category's ancestors
 *              →  its ProductType  →  the line's Company
 *
 * Company is the last resort (the accounting-org default). Product Type sits above
 * the company default so a type can name Sales once and every product of that type
 * inherits it, while a category or product can still override.
 *
 * Most specific wins; the first link found at any level ends the walk. Nothing resolves → we
 * FAIL LOUDLY (plan D5: "fail loudly" — never silently book to a default account).
 *
 * COMPANY INVARIANT (plan D6): the resolved account MUST belong to the order line company's
 * LEGAL ENTITY — the company itself, unless it is a Division, Department or Branch, which uses the
 * books of the first company above it of any other type (`AccountingEngineBase.LegalEntityFor`,
 * golive #313). Accounting derives a JE's company from `GLAccount.CompanyID` and takes no CompanyID
 * in its contract (their CH-2), so a mis-resolved account would silently book revenue to the wrong
 * legal entity with nothing downstream to catch it. This class is therefore the ONLY place that
 * invariant can be enforced, and it hard-blocks — mapping across legal entities is refused entirely.
 *
 * A Division owns no accounts, so every lookup is scoped to its legal entity's accounts, and the
 * company-level default is looked for on the Division's own company record first, then on its legal
 * entity's. Its entries therefore carry the legal entity's accounts, and the line's dimension tags
 * keep its revenue separable.
 *
 * CONNECTS TO:
 *   PRIMITIVE: AccountingEngineBase.ResolveLinkedAccount (@mj-biz-apps/accounting-engine-base)
 *   CALLER:    OrderJournalEntryFactory (./OrderJournalEntryFactory.ts)
 */
import { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import { LoadOrdersEngine, OrdersEngine } from '@mj-biz-apps/orders-entities';

/** GL account roles this app books against (seeded by accounting's metadata). */
export const GL_ROLE = {
    AccountsReceivable: 'Accounts Receivable',
    Sales: 'Sales',
    SalesDiscounts: 'Sales Discounts',
    DeferredRevenue: 'Deferred Revenue',
    SalesReturnsAndAllowances: 'Sales Returns and Allowances',
    /**
     * Expense (or allowance) debited when an uncollectible receivable is written off
     * (bc-aidp-next-golive#496). Configurable via `OrdersSettings.BadDebtExpenseGLRole`.
     */
    BadDebtExpense: 'Bad Debt Expense',
    /** Where captured cash lands. Company-level only — a payment has no product to walk from. */
    Cash: 'Cash',
    /**
     * The provider's cut on a capture (D18). NOT seeded by accounting's starter roles, so callers
     * must tolerate it failing to resolve — see PaymentJournalEntryFactory, which books the gross
     * to Cash and reports the shortfall rather than silently misstating the bank line.
     */
    ProcessingFee: 'Processing Fee',
    /**
     * What the company OWES on an unredeemed gift card (D44).
     *
     * Selling a gift card earns nothing — money has come in and goods are owed — so the credit leg
     * is a liability, not revenue. Recognising at issue and again at redemption is the classic
     * gift-card double-count, and it is invisible in the ledger because both entries balance.
     *
     * NOT seeded by accounting's starter roles, so callers must tolerate it failing to resolve. The
     * fallback is Deferred Revenue, which is the same SHAPE of obligation and keeps the entry
     * correct and balanced — just coarser than a dedicated card liability. See
     * OrderJournalEntryFactory, which records that it fell back rather than doing it silently.
     */
    GiftCardLiability: 'Gift Card Liability',
    /**
     * The contract asset: revenue EARNED AHEAD OF BILLING — service delivered that the contract does
     * not yet let us invoice. A live account under D92, resolved by both of its ordering rules.
     *
     * Recognising revenue debits Deferred down to what has been billed and then debits this account
     * for the rest; invoicing an instalment credits this account down to zero before it opens any
     * new Deferred. Both rules are {@link SplitContraLegs} in ContractBalance.ts.
     *
     * NOT seeded by accounting's starter roles — the role row travels with a release's
     * Metadata_Sync — but unlike GiftCardLiability it has NO fallback. An entry that needs this leg
     * and finds nothing linked is refused ({@link UnbilledReceivableNotLinkedError}): posting it to
     * Deferred Revenue would put a contract asset in a liability account with nothing on screen to
     * say so (golive #261). An entry with no Unbilled leg never resolves the role, so a company that
     * bills in advance is unaffected.
     *
     * THE NAME IS A CROSS-REPO CONTRACT. Orders resolves roles by accounting's exact `Name` string,
     * so this has to agree with bizapps-accounting's seeded row character for character; a
     * one-character drift resolves nothing and every entry still balances.
     */
    UnbilledReceivable: 'Unbilled Receivable',
    /**
     * Cash received against an instalment that has not been invoiced — money held ahead of billing
     * (#234 review, Andrew). Credited at capture for the part no invoice covers, debited when that
     * cash is refunded, and cleared against AR when the instalment is issued.
     *
     * NO FALLBACK. Finance may link it to a dedicated account or to Deferred Revenue; the entries are
     * the same either way, so there is no reason to guess. An entry that needs this leg and finds
     * nothing linked is refused ({@link CustomerDepositsNotLinkedError}). An entry with no deposit
     * leg never resolves the role, so an unscheduled order is unaffected.
     *
     * A CROSS-REPO CONTRACT like the role above: seeded by bizapps-accounting's
     * `metadata/gl-account-roles`, matched here by exact `Name`.
     */
    CustomerDeposits: 'Customer Deposits',
} as const;

export type GLRole = (typeof GL_ROLE)[keyof typeof GL_ROLE];

/** MJ Entity IDs for the records the account links hang off. */
export interface ResolverEntityIDs {
    Product: string;
    ProductCategory: string;
    ProductType: string;
    Company: string;
}

/**
 * Why a role failed to resolve.
 *
 * - `NotLinked` — nothing in the walk links an account for the role. A caller may decide the role
 *   is optional and fall back.
 * - `CrossCompany` — an account is linked but belongs to another company (plan D6). Never
 *   recoverable: the entry would book to the wrong legal entity, so no caller may fall back on it.
 * - `MissingDimensions` — the account's link lists dimensions a journal entry line built from it
 *   must carry, and the line does not carry them (#417). Never recoverable by falling back: the
 *   line would reach the ledger untagged. Raised by {@link RefuseUntaggedLines}.
 */
export type GLAccountResolutionFailure = 'NotLinked' | 'CrossCompany' | 'MissingDimensions';

export class GLAccountResolutionError extends Error {
    constructor(
        public readonly Role: string,
        public readonly ProductID: string,
        public readonly Failure: GLAccountResolutionFailure,
        message: string,
    ) {
        super(message);
        this.name = 'GLAccountResolutionError';
    }
}

/**
 * True only when `err` says nothing is linked for the role. A caller that tolerates an unlinked
 * role must test with this and rethrow everything else — a bare `catch` would also swallow the
 * D6 cross-company refusal and any database error, and quietly book the fallback account.
 */
export function IsRoleNotLinked(err: unknown): err is GLAccountResolutionError {
    return err instanceof GLAccountResolutionError && err.Failure === 'NotLinked';
}

/**
 * The refusal for an entry that needs an Unbilled Receivable leg when no account is linked for the
 * role (golive #261).
 *
 * Posting the leg to Deferred Revenue instead would balance and misstate no revenue, but it books a
 * contract asset into a liability account and nothing on any screen would say so. A configuration
 * gap stops the entry rather than changing what it means — the same answer as a missing Sales or
 * AR link.
 *
 * @param where names the entry for the person reading the error, e.g. `Order 1042 line 2`
 * @param cause the resolver's own `NotLinked` error; anything else is rethrown by the caller
 */
export function UnbilledReceivableNotLinkedError(
    where: string,
    companyID: string,
    amount: number,
    cause: GLAccountResolutionError,
): GLAccountResolutionError {
    return new GLAccountResolutionError(
        cause.Role,
        cause.ProductID,
        'NotLinked',
        `${where}: ${Math.abs(amount).toFixed(2)} of this entry is revenue earned ahead of billing and ` +
            `belongs in '${GL_ROLE.UnbilledReceivable}', but no '${GL_ROLE.UnbilledReceivable}' GL ` +
            `account is linked for company ${companyID}. Nothing was posted. Link the company's ` +
            `'${GL_ROLE.UnbilledReceivable}' account in Accounting's Account Links (one per company; see ` +
            `bizapps-accounting docs/unbilled-receivable-seeding.md), then try again.`,
    );
}

/**
 * The refusal for an entry that needs a Customer Deposits leg when no account is linked for the
 * role. Same shape as {@link UnbilledReceivableNotLinkedError}: what the money is, which role and
 * company, that nothing was posted, and where to link it.
 *
 * @param where names the entry for the person reading the error, e.g. `Payment PAY-000123 on order 1042`
 * @param cause the resolver's own `NotLinked` error; anything else is rethrown by the caller
 */
export function CustomerDepositsNotLinkedError(
    where: string,
    companyID: string,
    amount: number,
    cause: GLAccountResolutionError,
): GLAccountResolutionError {
    return new GLAccountResolutionError(
        cause.Role,
        cause.ProductID,
        'NotLinked',
        `${where}: ${Math.abs(amount).toFixed(2)} of this entry is cash held ahead of billing and ` +
            `belongs in '${GL_ROLE.CustomerDeposits}', but no '${GL_ROLE.CustomerDeposits}' GL account ` +
            `is linked for company ${companyID}. Nothing was posted. Link the company's ` +
            `'${GL_ROLE.CustomerDeposits}' account in Accounting's Account Links (a dedicated deposits ` +
            `account, or the Deferred Revenue account; see bizapps-accounting ` +
            `docs/customer-deposits-seeding.md), then try again.`,
    );
}

/**
 * Resolve Customer Deposits, turning "nothing linked" into {@link CustomerDepositsNotLinkedError}.
 * A cross-company link (D6) or any other error is rethrown as it is.
 */
export async function RefuseUnlinkedCustomerDeposits(
    resolve: () => Promise<string>,
    where: string,
    companyID: string,
    amount: number,
): Promise<string> {
    try {
        return await resolve();
    } catch (err) {
        if (!IsRoleNotLinked(err)) throw err;
        throw CustomerDepositsNotLinkedError(where, companyID, amount, err);
    }
}

interface CategoryRow {
    ID: string;
    ParentProductCategoryID: string | null;
}

/** A dimension a GL account link requires, by id and by the code a person recognises. */
export interface RequiredDimension {
    DimensionID: string;
    Code: string;
}

/** What the link lookup answers: the account, its company, and what the winning link requires. */
export interface LinkedAccountHit {
    GLAccountID: string;
    CompanyID: string;
    /**
     * The winning link's `GLAccountLinkDimension` rows: the dimensions a journal entry line built
     * from this link must carry. Empty, or absent, when the link requires none.
     */
    RequiredDimensions?: RequiredDimension[];
    /** The account as a person reads it (code and name); the id when the account is not cached. */
    AccountLabel?: string;
    /** The account's code and name, separately, for a screen that lays them out apart. */
    AccountCode?: string;
    AccountName?: string;
}

/**
 * A level of the walk, most specific first. `ParentCategory` is any ancestor of the product's
 * category; `LegalEntity` appears only for a Division, Department or Branch, whose company default
 * is looked for on its own record and then on its legal entity's.
 */
export type GLWalkLevel = 'Product' | 'Category' | 'ParentCategory' | 'ProductType' | 'Company' | 'LegalEntity';

/** One lookup the walk made, and what it found. */
export interface GLWalkStep {
    Level: GLWalkLevel;
    /** The record whose links were looked up. */
    RecordID: string;
    /** The link in force at this level for the role, or null when there is none. */
    Hit: LinkedAccountHit | null;
    /** True for the step booking stops on: the first one with a link. */
    Won: boolean;
}

/** What {@link GLAccountResolver.Explain} answers for one role. */
export interface GLRoleExplanation {
    Role: GLRole;
    /**
     * Every level of the walk, in the order booking tries them. Booking stops at the winner; the
     * steps after it are still looked up so a reader can see what a more specific link overrides.
     */
    Steps: GLWalkStep[];
    /** The account booking would use; null when it would refuse. */
    GLAccountID: string | null;
    /** Why booking would refuse, or null when the role resolves. */
    Failure: Exclude<GLAccountResolutionFailure, 'MissingDimensions'> | null;
    /** Booking's own refusal, word for word, or null when the role resolves. */
    Message: string | null;
}

/** One successful resolution, as {@link GLAccountResolver.TakeResolved} hands it back. */
export interface ResolvedAccountRequirement {
    Role: string;
    GLAccountID: string;
    AccountLabel: string;
    RequiredDimensions: RequiredDimension[];
}

/** The JE line fields the dimension check reads; `JELineDraft` satisfies it. */
export interface TaggedJELine {
    GLAccountID: string;
    DebitAmount?: number;
    CreditAmount?: number;
    Dimensions?: Array<{ DimensionID: string; DimensionValueID: string }>;
}

/**
 * Refuse journal entry lines that lack a dimension their account's link requires (#417).
 *
 * A GL account link can list dimensions (`GLAccountLinkDimension`) that every journal entry line
 * built from it must carry. Accounting takes the dimensions it is handed and checks only that each
 * value belongs to its dimension, so a line missing one posts untagged and the gap shows only in
 * the ledger. This is the check that stops it, run on the FINISHED lines — after Dimension
 * Defaults, the derived tags and the line's own tag are merged — so it judges exactly what would
 * post.
 *
 * ONLY LINES THAT POST ARE JUDGED. A zero-amount line is dropped before submission, and an account
 * resolved but never written to (a fully comped line's AR) posts nothing to tag.
 *
 * `resolved` must cover only the resolutions made for the lines being checked: the same account can
 * be reached through different links for different products, each with its own requirement. Where
 * one account was reached through more than one link for the same lines, the requirements are
 * combined.
 *
 * @param where names the lines for the person reading the error, e.g. `Order 1042 line 2`
 * @throws GLAccountResolutionError with `Failure: 'MissingDimensions'`, naming each role, account
 *   and missing dimension code
 */
export function RefuseUntaggedLines(
    where: string,
    resolved: readonly ResolvedAccountRequirement[],
    lines: readonly TaggedJELine[],
): void {
    const key = (v: string) => v.trim().toLowerCase();
    const problems: string[] = [];
    const reported = new Set<string>();
    let firstRole = '';

    for (const line of lines) {
        if (!Number(line.DebitAmount ?? 0) && !Number(line.CreditAmount ?? 0)) continue;
        const reqs = resolved.filter((r) => key(r.GLAccountID) === key(line.GLAccountID));
        if (!reqs.length) continue;

        const carried = new Set((line.Dimensions ?? []).filter((d) => d.DimensionValueID).map((d) => key(d.DimensionID)));
        const missing = new Map<string, string>();
        for (const req of reqs) {
            for (const dim of req.RequiredDimensions) {
                if (!carried.has(key(dim.DimensionID))) missing.set(key(dim.DimensionID), dim.Code);
            }
        }
        if (!missing.size) continue;

        const roles = [...new Set(reqs.map((r) => r.Role))];
        const signature = `${key(line.GLAccountID)}|${[...missing.keys()].sort().join(',')}`;
        if (reported.has(signature)) continue;
        reported.add(signature);
        firstRole ||= roles[0];
        problems.push(
            `the '${roles.join("' / '")}' account ${reqs[0].AccountLabel} requires dimension ` +
                `${[...missing.values()].join(', ')}, which this line does not carry`,
        );
    }

    if (!problems.length) return;
    throw new GLAccountResolutionError(
        firstRole,
        null,
        'MissingDimensions',
        `${where}: ${problems.join('; ')}. Nothing was posted. Add a Dimension Default for the ` +
            `product (or its category, product type or company), or tag the line itself, then try again.`,
    );
}

/**
 * Resolves role→account for products, caching the category tree for the life of one booking.
 * Construct per unit of work; do not hold across requests (the category tree is read once).
 */
export class GLAccountResolver {
    private readonly _categoryParent = new Map<string, string | null>();
    private _categoriesLoaded = false;

    constructor(
        private readonly _entityIDs: ResolverEntityIDs,
        private readonly _provider: IMetadataProvider,
        private readonly _contextUser: UserInfo,
        /** Injected so this class stays testable without a live accounting engine. */
        private readonly _resolveLink: (
            entityId: string,
            recordId: string,
            role: string,
            asOf: Date,
            /** When given, only links whose ACCOUNT belongs to this company are considered (D71). */
            forCompanyID?: string,
        ) => LinkedAccountHit | null,
        /**
         * The company whose books a company uses (`AccountingEngineBase.LegalEntityFor`). Throws,
         * naming the company, when a Division's setup is incomplete. Defaults to the company itself,
         * which is every company until its profile says otherwise.
         */
        private readonly _legalEntityFor: (companyID: string) => string = (companyID) => companyID,
    ) {}

    /** Every successful resolution since the last {@link TakeResolved}, for the dimension check. */
    private readonly _resolved: ResolvedAccountRequirement[] = [];

    /**
     * Take what this resolver has resolved since the last call, and clear it.
     *
     * Feed it to {@link RefuseUntaggedLines} with the lines built from those resolutions. Take once
     * before building a unit (an order line, an instalment line) to discard earlier units' entries,
     * and once after: an account reached through one product's link must not lend its requirement
     * to another product that reached the same account through a different link.
     */
    public TakeResolved(): ResolvedAccountRequirement[] {
        return this._resolved.splice(0, this._resolved.length);
    }

    private record(role: string, hit: LinkedAccountHit): void {
        this._resolved.push({
            Role: role,
            GLAccountID: hit.GLAccountID,
            AccountLabel: hit.AccountLabel ?? hit.GLAccountID,
            RequiredDimensions: hit.RequiredDimensions ?? [],
        });
    }

    /**
     * Walk product → category → ancestors → product type → company for `role`.
     *
     * @param expectedCompanyID the order line's company; the resolved account must belong to it
     * @returns the resolved GL account UUID
     * @throws GLAccountResolutionError — `Failure: 'NotLinked'` when nothing resolves,
     *   `'CrossCompany'` when the account's company differs
     */
    public async Resolve(
        role: GLRole,
        /**
         * NULL for company-level roles. A payment clears a receivable for a COMPANY — there is no
         * product or category to walk from, so the company default is both the start and the end of
         * the resolution.
         */
        productID: string | null,
        productCategoryID: string | null,
        expectedCompanyID: string,
        asOf: Date,
        productTypeID?: string | null,
    ): Promise<string> {
        // The accounts must be the legal entity's: a Division books on its parent's books.
        const books = this._legalEntityFor(expectedCompanyID);
        let hit: LinkedAccountHit | null = null;
        for await (const step of this.walk(role, productID, productCategoryID, expectedCompanyID, books, asOf, productTypeID)) {
            if (step.Hit) {
                hit = step.Hit;
                break;
            }
        }

        if (!hit) throw this.notLinkedError(role, productID, expectedCompanyID, books);
        const refusal = this.otherBooksError(hit, role, productID, expectedCompanyID, books);
        if (refusal) throw refusal;
        this.record(role, hit);
        return hit.GLAccountID;
    }

    /**
     * The same walk as {@link Resolve}, reported step by step instead of booked (golive#439).
     *
     * Both run {@link walk}, so the account this names as the winner is the one `Resolve` returns for
     * the same arguments, and a refusal carries `Resolve`'s message. Nothing is recorded for the
     * dimension check: an explanation books nothing. Every level is looked up, including those after
     * the winner, so the reader sees what each more specific link overrides.
     *
     * @throws only what the legal-entity lookup throws for a Division whose setup is incomplete
     */
    public async Explain(
        role: GLRole,
        productID: string | null,
        productCategoryID: string | null,
        expectedCompanyID: string,
        asOf: Date,
        productTypeID?: string | null,
    ): Promise<GLRoleExplanation> {
        const books = this._legalEntityFor(expectedCompanyID);
        const steps: GLWalkStep[] = [];
        let winner: LinkedAccountHit | null = null;
        for await (const step of this.walk(role, productID, productCategoryID, expectedCompanyID, books, asOf, productTypeID)) {
            const won = !winner && !!step.Hit;
            if (won) winner = step.Hit;
            steps.push({ ...step, Won: won });
        }

        const refusal = winner
            ? this.otherBooksError(winner, role, productID, expectedCompanyID, books)
            : this.notLinkedError(role, productID, expectedCompanyID, books);
        if (refusal) {
            return { Role: role, Steps: steps, GLAccountID: null, Failure: refusal.Failure as 'NotLinked' | 'CrossCompany', Message: refusal.message };
        }
        return { Role: role, Steps: steps, GLAccountID: winner!.GLAccountID, Failure: null, Message: null };
    }

    /**
     * The walk itself — the one copy {@link Resolve} and {@link Explain} share.
     *
     * Lazy: each level is looked up only when the caller asks for the next step, so `Resolve`, which
     * stops at the first link, makes exactly the lookups it always made. Every lookup is scoped to
     * `books`, the legal entity's accounts.
     */
    private async *walk(
        role: GLRole,
        productID: string | null,
        productCategoryID: string | null,
        companyID: string,
        books: string,
        asOf: Date,
        productTypeID?: string | null,
    ): AsyncGenerator<Omit<GLWalkStep, 'Won'>> {
        const look = (level: GLWalkLevel, entityID: string, recordID: string): Omit<GLWalkStep, 'Won'> => ({
            Level: level,
            RecordID: recordID,
            Hit: this._resolveLink(entityID, recordID, role, asOf, books),
        });

        if (productID) yield look('Product', this._entityIDs.Product, productID);

        // Category, then each ancestor, nearest first.
        if (productCategoryID) {
            await this.ensureCategoriesLoaded();
            const seen = new Set<string>();
            let current: string | null = productCategoryID;
            let level: GLWalkLevel = 'Category';
            while (current && !seen.has(current)) {
                seen.add(current); // cycle guard — the DB CHECK blocks self-parenting, not longer loops
                yield look(level, this._entityIDs.ProductCategory, current);
                level = 'ParentCategory';
                current = this._categoryParent.get(current) ?? null;
            }
        }

        if (productTypeID) yield look('ProductType', this._entityIDs.ProductType, productTypeID);

        // The company default: the line company's own record, then, for a Division, its legal entity's.
        yield look('Company', this._entityIDs.Company, companyID);
        if (!UUIDsEqual(books, companyID)) yield look('LegalEntity', this._entityIDs.Company, books);
    }

    /** The refusal when nothing in the walk links an account for the role. */
    private notLinkedError(
        role: GLRole,
        productID: string | null,
        expectedCompanyID: string,
        books: string,
    ): GLAccountResolutionError {
        const where = UUIDsEqual(books, expectedCompanyID)
            ? `company ${expectedCompanyID}`
            : `company ${expectedCompanyID} or its legal entity ${books}`;
        return new GLAccountResolutionError(
            role,
            productID,
            'NotLinked',
            productID
                ? `No GL account is linked for role '${role}'. Checked the product, its category ` +
                  `tree, its product type, and the company default for ${where}. ` +
                  `Link an account for this role (product, category, product type, or company) before booking.`
                : `No GL account is linked for role '${role}' at the company level for ${where}. ` +
                  `This role is resolved company-wide (there is no product involved), so link an ` +
                  `account to the company before booking.`,
        );
    }

    /**
     * Plan D6 — hard block. Accounting takes no CompanyID; the account IS the company, so an account
     * outside the line company's legal entity would post to the wrong books. Null when the account
     * is on the right books.
     */
    private otherBooksError(
        hit: { GLAccountID: string; CompanyID: string },
        role: string,
        productID: string | null,
        expectedCompanyID: string,
        books: string,
    ): GLAccountResolutionError | null {
        if (UUIDsEqual(hit.CompanyID, books)) return null;
        const target = UUIDsEqual(books, expectedCompanyID)
            ? `company ${expectedCompanyID}`
            : `company ${expectedCompanyID}, whose legal entity is ${books}`;
        return new GLAccountResolutionError(
            role,
            productID,
            'CrossCompany',
            `GL account ${hit.GLAccountID} resolved for role '${role}' belongs to company ` +
                `${hit.CompanyID}, but this books to ${target}. ` +
                `Cross-company account mapping is refused — the journal entry would book revenue ` +
                `to the wrong legal entity.`,
        );
    }

    /**
     * Resolve a link for an ARBITRARY record, with no walk (D71).
     *
     * The product walk answers "what account does this product's revenue go to". Some things are not
     * products and have no category tree — a charge type, for instance — so they are looked up
     * directly. Returns null rather than throwing: the caller knows whether the absence is fatal.
     *
     * The company invariant still applies. An account belonging to another company is refused for
     * exactly the reason D6 gives: accounting derives the entry's company FROM the account, so a
     * mis-resolved one books to the wrong legal entity with nothing downstream to catch it.
     */
    public async ResolveForRecord(
        role: GLRole,
        entityID: string,
        recordID: string,
        expectedCompanyID: string,
        asOf: Date,
    ): Promise<string | null> {
        const books = this._legalEntityFor(expectedCompanyID);
        const hit = this._resolveLink(entityID, recordID, role, asOf, books);
        if (!hit) return null;
        const refusal = this.otherBooksError(hit, role, recordID, expectedCompanyID, books);
        if (refusal) throw refusal;
        this.record(role, hit);
        return hit.GLAccountID;
    }

    /** Category tree from OrdersEngine — pointer-chasing after this. */
    private async ensureCategoriesLoaded(): Promise<void> {
        if (this._categoriesLoaded) return;
        await LoadOrdersEngine(this._provider, this._contextUser);
        for (const row of OrdersEngine.Instance.ProductCategories) {
            this._categoryParent.set(row.ID, row.ParentProductCategoryID ?? null);
        }
        this._categoriesLoaded = true;
    }
}
