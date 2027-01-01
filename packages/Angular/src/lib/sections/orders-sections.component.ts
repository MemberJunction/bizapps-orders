/**
 * @fileoverview The five Explorer tabs.
 *
 * Each class is registered with `@RegisterClass(BaseResourceComponent, '<DriverClass>')`
 * under the name the Application's `DefaultNavItems` reference
 * (`metadata/applications/.orders-application.json`), which is what makes these
 * plug into MJ Explorer with no host-side wiring: Explorer reads the nav metadata,
 * asks the class factory for the driver class, and mounts it as a tab.
 *
 * Each section is deliberately thin. It owns three things — its rail, which
 * sub-page is showing, and remembering that across sessions — and delegates the
 * frame to {@link MJOSectionShellComponent} and the content to the sub-page
 * components. Anything more here would be logic that belongs to a page.
 *
 * SUB-PAGE HOSTING. Pages are created once and CACHED, so switching rails and
 * coming back does not discard a half-entered order. That is not an optimisation;
 * an order taker who loses their work to a mis-click stops trusting the tool.
 *
 * @module @mj-biz-apps/orders-ng
 */

import {
    ChangeDetectorRef,
    Component,
    Directive,
    OnInit,
    Type,
    ViewChild,
    ViewContainerRef,
    inject,
    type ComponentRef,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { RegisterClass } from '@memberjunction/global';
import { BaseResourceComponent } from '@memberjunction/ng-shared';
import type { MJLeftNavSection } from '@memberjunction/ng-ui-components';
import { MJBadgeComponent } from '@memberjunction/ui-primitives-core/angular';
import { UserInfoEngine, type ResourceData } from '@memberjunction/core-entities';

import { MJOSectionShellComponent } from './section-shell.component';
import { MJOPricingScheduler } from '../services/pricing-scheduler.service';

import type { OrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import { MJOOrdersListPageComponent } from '../pages/orders/orders-list.page';
import { MJOOrdersDashboardPageComponent } from '../pages/orders/orders-dashboard.page';
import { MJOFulfillmentPageComponent } from '../pages/orders/fulfillment.page';
import { MJOPaymentsListPageComponent } from '../pages/payments/payments-list.page';
import { MJORefundPageComponent } from '../pages/payments/refund.page';
import { MJOAccountCreditPageComponent } from '../pages/payments/account-credit.page';
import { MJOPaymentsDashboardPageComponent } from '../pages/payments/payments-dashboard.page';
import { MJOOverduePageComponent } from '../pages/receivables/overdue.page';
import { MJOBillingPageComponent } from '../pages/receivables/billing.page';
import { MJOExternalInvoicingQueuePageComponent } from '../pages/receivables/external-invoicing-queue.page';
import { MJOProgressPageComponent } from '../pages/receivables/progress.page';
import { MJOCustomerARPageComponent } from '../pages/receivables/customer-ar.page';
import { MJOSubscriptionsPageComponent } from '../pages/subscriptions/subscriptions.page';
import { MJORenewalsPageComponent } from '../pages/subscriptions/renewals.page';
import { MJOStandingOrdersPageComponent } from '../pages/subscriptions/standing-orders.page';
import { MJOProductsPageComponent, MJOChargesTaxPageComponent } from '../pages/catalog/products.page';
import { MJOPricingPageComponent, MJOPromotionsPageComponent } from '../pages/catalog/pricing.page';
import { MJOReturnPageComponent } from '../pages/orders/return.page';
import { MJAlertComponent, MJButtonDirective } from '@memberjunction/ng-ui-components';
import { CompositeKey, Metadata } from '@memberjunction/core';
import { MJO_ENTITIES } from '../data/entity-names';
import type { RecordOpenRequest } from '../pages/workspace-requests';
import { GetCatalogOptions, GetPaymentTypes, type MJOProductOption } from '../data/orders-queries';

/**
 * An order and its lines, loaded together.
 *
 * A free function rather than a service method: it constructs an entity and asks it to load itself,
 * which is `docs/ui-architecture.md`'s definition of work that does not belong behind an injectable.
 */
async function loadOrder(orderHeaderID: string): Promise<OrderHeaderEntity | null> {
    const md = new Metadata();
    const order = await md.GetEntityObject<OrderHeaderEntity>(MJO_ENTITIES.OrderHeader);
    return (await order.LoadWithLines(orderHeaderID)) ? order : null;
}

import {
    BuildLeftNavSections,
    CATALOG_SUB_PAGES,
    ORDERS_SUB_PAGES,
    PAYMENTS_SUB_PAGES,
    RECEIVABLES_SUB_PAGES,
    SUBSCRIPTIONS_SUB_PAGES,
    type OrdersNavBadges,
    type OrdersSubPage,
} from './section-nav.model';

interface SubscribableEvent<T> {
    subscribe(observer: (value: T) => void): { unsubscribe(): void };
}

export interface MJOTenderOption {
    ID: string;
    Code: string;
    Name: string;
    RequiresReference: boolean;
    RequiresInstrument: boolean;
}

interface MJOSharedPageInputs {
    Catalog: MJOProductOption[];
    Tenders: MJOTenderOption[];
    Draft?: OrderHeaderEntity;
    OrderID?: string;
}

export interface MJOOrdersPageInstance {
    ngOnInit?(): void | Promise<void>;
    ApplyAddress?: (params: Record<string, string>) => void;
    OnShown?: () => Promise<void> | void;
    Reset?: () => Promise<void> | void;
    NavigateRequested?: SubscribableEvent<string>;
    AddressChanged?: SubscribableEvent<Record<string, string | null>>;
    OrderOpened?: SubscribableEvent<{ ID?: string } | string>;
    PaymentOpened?: SubscribableEvent<{ ID?: string } | string>;
    ProductOpened?: SubscribableEvent<{ ID?: string } | string>;
    SubscriptionOpened?: SubscribableEvent<{ ID?: string } | string>;
    RecordOpenRequested?: SubscribableEvent<RecordOpenRequest>;
    RecordCreateRequested?: SubscribableEvent<string>;
    ConfirmRequested?: SubscribableEvent<OrderHeaderEntity>;
    OrderConfirmed?: SubscribableEvent<string>;
    EscalateRequested?: SubscribableEvent<OrderHeaderEntity>;
}

/**
 * Shared behaviour for the five sections: rail construction, active-page state,
 * per-user persistence of where someone was, and cached sub-page mounting.
 *
 * A `@Directive` rather than a plain class so Angular's compiler accepts the
 * `@ViewChild` declared here and inherited by each concrete section — the
 * documented way to share member decorators across component subclasses.
 */
@Directive()
export abstract class MJOSectionBaseComponent extends BaseResourceComponent implements OnInit {
    /** Where a sub-page is created. Declared once, inherited by all five sections. */
    @ViewChild('pageHost', { read: ViewContainerRef, static: false })
    protected pageHost?: ViewContainerRef;

    private readonly cdr = inject(ChangeDetectorRef);

    /** The rail, rebuilt whenever a badge count changes. */
    public NavSections: MJLeftNavSection[] = [];

    /** Which sub-page is showing. */
    public ActivePageId: string | null = null;

    public IsLoading = false;
    public LoadError: string | null = null;

    /** Live counts the rail badges. Sections refresh these; zero badges do not render. */
    protected badges: OrdersNavBadges = {};

    protected readonly mounted = new Map<string, ComponentRef<MJOOrdersPageInstance>>();

    /** The section's pages, in rail order. */
    protected abstract get subPages(): OrdersSubPage[];

    /** Key under which this section remembers the user's last page. */
    protected abstract get preferenceKey(): string;

    /**
     * Component type for a page id, or `null` while a page is still to be built.
     * Returning null renders the "not built yet" notice rather than throwing —
     * a rail item that cannot open is a bug, but a blank tab is a worse one.
     */
    protected abstract resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null;

    public override ngOnInit(): void {
        super.ngOnInit();
        this.NavSections = BuildLeftNavSections(this.subPages, this.badges);
        // A link that names something a page shows (a customer on Customer A/R) opens that page,
        // whatever page this user was last on.
        this.address = { ...this.GetQueryParams() };
        this.ActivePageId = this.pageForAddress(this.address) ?? this.restorePageId();
        // The host view has to exist before a page can be created into it, AND the
        // page must be created outside the change-detection pass that is running now.
        //
        // WHY NOT queueMicrotask. Microtasks drain before the CD cycle finishes, so
        // the page was constructed inside this turn. Its `ngOnInit` is async, so the
        // fetch resolved between Angular's check pass and its dev-mode verify pass —
        // NG0100, which ABORTS the rest of that update. Nothing schedules another
        // tick afterwards, so the DOM stayed frozen on the pre-fetch render: the
        // Orders dashboard sat at "0 open orders / $0.00" against a database holding
        // 73 orders, and looked like a quiet day rather than a bug.
        //
        // A macrotask lands after the cycle completes, so the child's fetch resolves
        // in its own tick and simply re-renders.
        setTimeout(async () => {
            await this.showPage(this.ActivePageId!);
            this.LoadedAt = new Date();
            this.NotifyLoadComplete();
            // Mounting the page and stamping the timestamp both change what the
            // header and the rail render. Writing the DOM here keeps that inside
            // one pass — without it the nav's active index is read as -1 before
            // the mount and 2 after, which is NG0100 and freezes the section the
            // same way it froze the pages.
            this.cdr.detectChanges();
        });
    }

    /**
     * This tab's address as the section last knew it.
     *
     * KEPT HERE, NOT READ FROM `GetQueryParams()` EACH TIME. That call returns what the tab was
     * opened with: the shell replaces the tab's configuration on every change, so the copy this
     * component was mounted with never moves. Seeded once, then kept current from what the shell
     * delivers (`OnQueryParamsChanged`, which also echoes this section's own writes) and from what
     * the section writes.
     */
    protected address: Record<string, string> = {};

    /**
     * The page a tab address belongs to, or null when the address names nothing page-specific.
     * A section whose pages keep state in the address overrides this.
     */
    protected pageForAddress(_params: Record<string, string>): string | null {
        return null;
    }

    /** The address keys to clear when the user leaves the page {@link pageForAddress} names. */
    protected get pageAddressKeys(): string[] {
        return [];
    }

    /**
     * Back, Forward or a link changed this tab's address: hand it to the page it belongs to.
     *
     * THE SECTION OWNS THE TAB, SO THE SECTION TALKS TO THE SHELL. A page that wrote the address
     * itself would have to use "the active tab", which is whatever the user is looking at, and a
     * cached page finishing work in the background would then rewrite another tab's link.
     */
    protected override OnQueryParamsChanged(params: Record<string, string>, _source: 'popstate' | 'deeplink'): void {
        this.address = { ...params };
        const target = this.pageForAddress(params);
        // Showing the page delivers the address to it, so both branches end with the page told.
        if (target && target !== this.ActivePageId) void this.OnPageSelected(target);
        else this.deliverAddress(this.mounted.get(this.ActivePageId ?? ''));
    }

    /** Write to this tab's address and remember what was written; the shell's echo arrives later. */
    private writeAddress(params: Record<string, string | null>): void {
        const next = { ...this.address };
        for (const [key, value] of Object.entries(params)) {
            if (value === null) delete next[key];
            else next[key] = value;
        }
        this.address = next;
        this.UpdateQueryParams(params);
    }

    /** Give a page the tab's address, when it is a page that reads one. */
    private deliverAddress(ref: ComponentRef<MJOOrdersPageInstance> | undefined): void {
        ref?.instance.ApplyAddress?.(this.address);
    }

    /** Rail click handler. Also where a link or Back lands when it names another page of this section. */
    public async OnPageSelected(pageId: string): Promise<void> {
        // Leaving the page the address belongs to: take its keys out, or a reload or a copied link
        // would pull the user straight back to it.
        const owner = this.pageForAddress(this.address);
        if (owner && owner !== pageId && this.pageAddressKeys.length) {
            this.writeAddress(Object.fromEntries(this.pageAddressKeys.map((key) => [key, null])));
        }
        this.ActivePageId = pageId;
        this.persistPageId(pageId);
        await this.showPage(pageId);
        // Cached or new, the page is told the address it is being shown under. A page that kept
        // something open while it was off screen comes back matching the address, not ahead of it.
        this.deliverAddress(this.mounted.get(pageId));
        this.cdr.detectChanges();
    }

    /** Rebuild the rail after badge counts change. */
    protected refreshBadges(badges: OrdersNavBadges): void {
        this.badges = { ...this.badges, ...badges };
        this.NavSections = BuildLeftNavSections(this.subPages, this.badges);
    }

    /**
     * Mount a page, reusing the instance if it has been shown before.
     *
     * Cached views are detached rather than destroyed, which is what preserves a
     * part-typed order across a trip to another rail item.
     */
    protected async showPage(pageId: string): Promise<void> {
        const host = this.pageHost;
        if (!host) return;

        host.detach();

        const cached = this.mounted.get(pageId);
        if (cached) {
            host.insert(cached.hostView);

            // A CACHED PAGE STILL HAS TO BE TOLD WHICH RECORD TO OPEN. Clicking a row in All
            // orders sets PendingRecordID and navigates here; the fresh-mount path below hands
            // that to the page, but this path returned without doing so — so opening an order
            // worked exactly once, before the editor had ever been visited, and silently did
            // nothing every time after. From the user's side the row simply stopped responding.
            if (this.PendingRecordID) {
                const instance = cached.instance;
                if ('OrderID' in instance) cached.setInput('OrderID', this.PendingRecordID);
                else if ('RecordID' in instance) cached.setInput('RecordID', this.PendingRecordID);
                this.PendingRecordID = null;
                // The page is detached-and-reinserted rather than constructed, so nothing has
                // scheduled a check for it — without this the input lands and nothing repaints.
                cached.changeDetectorRef.detectChanges();
            }

            // A PAGE THAT MUST RE-READ ON EVERY VISIT says so by exposing `OnShown()`, the same
            // opt-in shape as `Reset()` below. Most cached pages are fine showing what they loaded;
            // one that lists money a later act can change (Account credits after a return, golive
            // #475) is not, and recreating every page on every visit would lose part-typed work.
            const page = cached.instance;
            if (typeof page.OnShown === 'function') {
                void Promise.resolve(page.OnShown()).finally(() => cached.changeDetectorRef.detectChanges());
            }
            return;
        }

        const type = this.resolvePage(pageId);
        if (!type) {
            // Say so, rather than showing an empty pane. A blank content area reads
            // as a broken app; a sentence reads as work in progress, which is what
            // it is while the sub-pages land one at a time.
            const label = this.subPages.find((p) => p.Id === pageId)?.Label ?? pageId;
            this.LoadError = `${label} is not built yet — see /mockups for the approved design.`;
            return;
        }

        try {
            // Load the shared inputs BEFORE constructing the page. A component
            // created imperatively runs `ngOnInit` on its first change detection,
            // so an input that arrives afterwards is an input that arrives too late.
            const inputs = await this.sharedInputs();

            // Another call may have created this page while the inputs were being read: a link
            // delivered just after mount asks for the page the first show is still building.
            const raced = this.mounted.get(pageId);
            if (raced) {
                host.detach();
                host.insert(raced.hostView);
                return;
            }

            // A page opened FOR A RECORD needs that record, not a blank one.
            // Opening an order used to set PendingRecordID and navigate, and the
            // editor — which only accepts a Draft — was handed an empty one, so
            // the screen came up blank and the click looked broken.
            if (this.PendingRecordID && (pageId === 'editor' || pageId === 'document')) {
                const draft = await loadOrder(this.PendingRecordID);
                if (draft) inputs.Draft = draft;
                inputs.OrderID = this.PendingRecordID;
                this.PendingRecordID = null;
            }

            const ref = host.createComponent(type);
            const instance = ref.instance;
            for (const [name, value] of Object.entries(inputs)) {
                // `setInput` rather than assignment: it marks the view dirty and
                // runs ngOnChanges, which direct assignment on an imperatively
                // created component does not.
                if (value !== undefined && name in instance) ref.setInput(name, value);
            }

            this.wirePage(ref);
            this.mounted.set(pageId, ref);
            this.deliverAddress(ref);
            this.LoadError = null;
        } catch (e) {
            // A page that fails to construct must not take the section down with
            // it — the rail has to stay usable so the user can go somewhere else.
            this.LoadError = `That page could not be opened: ${e instanceof Error ? e.message : String(e)}`;
            // …and the banner has to actually appear. This assignment lands after an await on an
            // imperatively-created, zoneless component, so without a tick the user gets a blank
            // pane and no explanation — the failure state was itself invisible.
            this.cdr.detectChanges();
        }
    }

    /**
     * Connect a freshly created page to the section.
     *
     * A page created through `ViewContainerRef.createComponent` has NO template
     * binding its outputs — there is no host markup for Angular to wire. Every
     * `@Output()` on every page therefore emitted into nothing: the confirm button
     * fired `ConfirmRequested` at no listener, dashboard tiles fired
     * `NavigateRequested` at no listener, and list rows fired `OrderOpened` at no
     * listener. The pages looked complete and were inert.
     *
     * Subscribed by NAME and only when present, because the four sections host
     * different pages and a missing output is normal rather than an error.
     */
    private wirePage(ref: ComponentRef<MJOOrdersPageInstance>): void {
        const instance = ref.instance;

        const subscriptions: Array<{ unsubscribe(): void }> = [];

        const on = <T>(name: keyof MJOOrdersPageInstance, handler: (value: T) => void): void => {
            const output = instance[name] as SubscribableEvent<T> | undefined;
            if (!output?.subscribe) return;
            subscriptions.push(output.subscribe(handler));
        };

        // Navigation within the rail.
        on<string>('NavigateRequested', (pageId) => this.OnPageSelected(pageId));

        // A page that keeps state in the tab's address (the open customer on Customer A/R) asks the
        // section to write it: `UpdateQueryParams` is scoped to this section's own tab.
        on<Record<string, string | null>>('AddressChanged', (params) => this.writeAddress(params));

        // Opening a record routes to the page that shows it. Each carries its id,
        // which the destination reads on activation.
        on<{ ID?: string } | string>('OrderOpened', (row) => this.openEntity(MJO_ENTITIES.OrderHeader, row));
        on<{ ID?: string } | string>('PaymentOpened', (row) => this.openEntity(MJO_ENTITIES.PaymentHeader, row));
        on<{ ID?: string } | string>('ProductOpened', (row) => this.openEntity(MJO_ENTITIES.Product, row));
        on<{ ID?: string } | string>('SubscriptionOpened', (row) => this.openEntity(MJO_ENTITIES.Subscription, row));

        // Grids of any other entity open and create by NAME. The grid's New button only announces
        // the request; nothing creates a record unless the host routes it, and an unrouted request
        // fails with no error. Routing by entity name means a new grid needs no handler here.
        on<RecordOpenRequest>('RecordOpenRequested', (request) =>
            this.navigationService.OpenEntityRecord(request.EntityName, request.Key),
        );
        on<string>('RecordCreateRequested', (entityName) => this.navigationService.OpenNewEntityRecord(entityName));

        // The irreversible step. Straight to the engine — there is no dry run in front of it.
        on<OrderHeaderEntity>('ConfirmRequested', (draft) => void this.Confirm(draft));

        // The order workspace confirms in place — it owns the draft, so it does not hand one back
        // for the section's pre-flight. What the section still needs is to know an order now
        // EXISTS: any list or dashboard it has already mounted was read before the confirm and is
        // now stale. Dropping the cached pages makes the next visit re-read rather than show a
        // list the just-confirmed order is missing from.
        on<string>('OrderConfirmed', () => this.dropStalePages());
        // ESCALATION CARRIES THE DRAFT. This used to ignore the emitted payload and merely
        // navigate, so "open in full editor" landed on an empty workspace and the half-typed order
        // was silently gone — the button looked like it did nothing. Fast entry and the editor were
        // designed to share one draft instance; this is the handoff that makes that true.
        on<OrderHeaderEntity>('EscalateRequested', (draft) => {
            if (draft.ID) {
                this.navigationService.OpenEntityRecord(MJO_ENTITIES.OrderHeader, CompositeKey.FromID(draft.ID));
            }
        });

        // Pages are cached rather than destroyed on rail changes, so these live as
        // long as the section does — but a destroyed section must not leave them
        // holding a reference to it.
        ref.onDestroy(() => subscriptions.forEach((sub) => sub.unsubscribe()));
    }

    /**
     * Give a page the data its inputs expect.
     *
     * Set by NAME and only when the property exists, because the four sections
     * host different pages and an absent input is normal rather than an error —
     * the same shape as the output wiring above.
     *
     * The catalog is loaded ONCE per section and shared. Every page that needs it
     * needs the same list, and re-reading it per page would be a round trip to
     * produce an answer already in memory.
     */
    private async sharedInputs(): Promise<MJOSharedPageInputs> {
        const [Catalog, Tenders] = await Promise.all([
            this.catalogOptions(),
            this.tenderOptions(),
        ]);
        return { Catalog, Tenders };
    }

    private catalogCache: MJOProductOption[] | null = null;

    /** The product picker's options, shaped as it expects them. */
    private async catalogOptions(): Promise<MJOProductOption[]> {
        if (!this.catalogCache) {
            this.catalogCache = await GetCatalogOptions();
        }
        return this.catalogCache;
    }

    private tenderCache: MJOTenderOption[] | null = null;

    /** Tenders a payment can be taken on. */
    private async tenderOptions(): Promise<MJOTenderOption[]> {
        if (!this.tenderCache) {
            const types = await GetPaymentTypes();
            this.tenderCache = types.map((type) => ({
                ID: String(type.ID),
                Code: String(type.Code ?? ''),
                Name: String(type.Name ?? ''),
                RequiresReference: Boolean(type.RequiresReference),
                RequiresInstrument: Boolean(type.RequiresInstrument),
            }));
        }
        return this.tenderCache;
    }

    /** Remember which record a destination page should open, then go there. */
    protected openRecord(pageId: string, row: { ID?: string } | string): void {
        this.PendingRecordID = typeof row === 'string' ? row : (row?.ID ?? null);
        this.OnPageSelected(pageId);
    }

    /** Open an entity record in Explorer — same path as the generated form host. */
    protected openEntity(entityName: string, row: { ID?: string } | string): void {
        const id = typeof row === 'string' ? row : row?.ID;
        if (!id) return;
        this.navigationService.OpenEntityRecord(entityName, CompositeKey.FromID(id));
    }

    /** Set when a page was opened for a specific record. */
    public PendingRecordID: string | null = null;

    /* ── Header ─────────────────────────────────────────────────────────── */

    /**
     * The action the primary button performs, or null for a section that has no
     * single obvious thing to start.
     *
     * Deliberately per-section rather than a global "New order". On Receivables
     * and Catalog there is no one thing a person arrives wanting to create, and a
     * primary button that guesses is worse than none — it makes the wrong action
     * the most prominent one on the page.
     */
    protected get primaryAction(): { Label: string; Icon: string; PageId?: string; EntityName?: string } | null {
        return null;
    }

    /** When the visible data was last read. Shown so a stale screen can be spotted. */
    public LoadedAt: Date | null = null;

    /** The 'as of' chip. Time only — the date is today by construction. */
    public get LoadedAtDisplay(): string {
        if (!this.LoadedAt) return '';
        return this.LoadedAt.toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
    }

    /**
     * Re-read the active page.
     *
     * Destroys the cached instance rather than asking it to reload, because a page
     * has no reload contract — some load in `ngOnInit`, some on a preset change,
     * and inventing an interface every page must implement to support one button
     * is more surface than the button is worth. Recreating runs whatever the page
     * already does on mount.
     */
    public RefreshActivePage(): void {
        const pageId = this.ActivePageId;
        if (!pageId) return;
        const cached = this.mounted.get(pageId);
        if (cached) {
            this.mounted.delete(pageId);
            cached.destroy();
        }
        void this.showPage(pageId);
        this.LoadedAt = new Date();
    }

    /** Start the section's primary action. */
    public StartPrimary(): void {
        const action = this.primaryAction;
        if (!action) return;

        if (action.EntityName) {
            this.navigationService.OpenEntityRecord(action.EntityName, new CompositeKey());
            return;
        }

        if (action.PageId) {
            this.OnPageSelected(action.PageId);

            // STARTING SOMETHING NEW MEANS A BLANK SURFACE. Pages are cached and re-inserted rather
            // than rebuilt (that is what preserves a part-typed order across a trip to another rail
            // item), so navigating alone hands back whatever was on screen last time. A page that can
            // be started fresh says so by exposing `Reset()`; one that must NOT be blanked simply does
            // not, which is why this asks rather than destroying the cached view.
            const page = this.mounted.get(action.PageId)?.instance;
            if (typeof page?.Reset === 'function') void page.Reset();
        }
    }

    /* ── Confirm ────────────────────────────────────────────────────────── */

    private readonly entry = inject(MJOPricingScheduler);

    /** A confirm is in flight — the button says so and cannot be pressed twice. */
    public Confirming = false;
    /** Why the last confirm was refused, rendered verbatim. Null when there is nothing to say. */
    public ConfirmError: string | null = null;

    /**
     * Confirm an order. THE ENGINE IS THE ONLY AUTHORITY, AND IT IS ASKED ONCE.
     *
     * This used to open a pre-flight backed by `Orders.PreviewConfirm`, which ran the
     * REAL confirm inside a rolled-back transaction so it could show the journal
     * entries the commit would write. Truthful, and far too expensive: every confirm
     * booked the order twice, and the button was GATED on the throwaway run, so a
     * transient failure in the half nobody would ever see blocked the half that
     * mattered. Repeatedly, that presented as "the confirm button does nothing".
     *
     * So there is no dry run. `Orders.ConfirmOrder` either books — journal entries,
     * subscriptions, entitlements, the initial payment, one transaction — or it is
     * refused with a reason. Every rule that was pre-checked is still enforced, by
     * `OrderEntityServer.ValidateAsync` and the booking walk; the difference is that
     * the refusal now reaches the user as itself rather than as a prediction of
     * itself. `MJOPricingScheduler.Confirm` throws on refusal, and the catch below
     * puts that sentence on screen.
     *
     * A richer pre-flight can come back, but it must be built on a read-only decide
     * pass (the shape `Orders.PreviewPrice` already has), never on a save.
     */
    public async Confirm(draft: OrderHeaderEntity): Promise<void> {
        if (this.Confirming) return;
        this.Confirming = true;
        this.ConfirmError = null;
        this.cdr.detectChanges();

        try {
            const output = await draft.Confirm();

            // A CONFIRMED ORDER OPENS IN THE EDITOR. Both lanes, one destination.
            //
            // The order is the thing that was just created and it is the thing the user
            // wants to see, so the confirm ends by putting it on screen — with its number,
            // its status, its lines and (once the confirm has booked them) its journal
            // entries and subscriptions. Every previous ending was a step away from it:
            // fast entry blanked its own form, and the editor navigated to the list.
            //
            // Supersedes the fast-entry "stay put and clear" behaviour. That treated the
            // lane as a QUEUE — book one, start the next — which is a real workflow and
            // will want a way back; the trade is deliberate (Marcelo, 2026-08-07) and
            // taking the queue behaviour further is deferred until the editor path is
            // proven. What is NOT lost is the reason it existed: whatever replaces it must
            // never leave the next order starting as an edit of the last one, which is how
            // a line gets billed twice.
            //
            // dropStalePages FIRST. Pages are cached and re-inserted with the data they
            // originally loaded, so a cached list or editor read before this order existed
            // would show a world without it — indistinguishable, from the user's side,
            // from the confirm having done nothing, which is how it was reported and how
            // they were led to press confirm again.
            this.dropStalePages();

            if (draft.ID) {
                this.navigationService.OpenEntityRecord(MJO_ENTITIES.OrderHeader, CompositeKey.FromID(draft.ID));
                return;
            }

            // No id came back — the confirm reported success without saying WHAT it
            // created. Nothing to open, so fall back to the list rather than leaving the
            // user on a form that no longer describes anything.
            await this.OnPageSelected('list');
        } catch (e) {
            // `Confirm` THROWS on a refusal. Without this catch the rejection escapes the handler,
            // nothing is set, and the screen sits there — precisely the silent confirm the throw
            // was added to eliminate, reintroduced one layer up.
            this.ConfirmError = e instanceof Error ? e.message : String(e);
        } finally {
            this.Confirming = false;
            // MUST tick. Everything above lands after an `await`, and this component is created
            // imperatively (no host template, zoneless), so assigning state repaints nothing on its
            // own. Without this the order really IS booked but the screen never says so — which
            // reads as failure and invites a second confirm.
            this.cdr.detectChanges();
        }
    }

    /** Dismiss the refusal banner. */
    public ClearConfirmError(): void {
        this.ConfirmError = null;
    }

    /**
     * Throw away cached pages so the next visit re-reads.
     *
     * The ACTIVE page is kept: it is on screen, the user is looking at it, and destroying it under
     * them would blank the view mid-interaction. Everything else is a snapshot of the world before
     * whatever just changed.
     */
    private dropStalePages(): void {
        for (const [pageId, ref] of this.mounted) {
            if (pageId === this.ActivePageId) continue;
            ref.destroy();
            this.mounted.delete(pageId);
        }
    }

    /** First page in the rail — the fallback when nothing is remembered. */
    protected get defaultPageId(): string {
        return this.subPages[0]?.Id ?? '';
    }

    /**
     * Restore the last page this user was on.
     *
     * Guarded, and falls back to the default rather than throwing: an unknown id
     * means the rail was renamed since the preference was written, and stranding
     * someone on a blank tab because of a rename is the wrong trade.
     */
    protected restorePageId(): string {
        try {
            const saved = UserInfoEngine.Instance.GetSetting(this.preferenceKey);
            if (saved && this.subPages.some((p) => p.Id === saved)) return saved;
        } catch {
            /* user settings unavailable — the default is a fine answer */
        }
        return this.defaultPageId;
    }

    protected persistPageId(pageId: string): void {
        try {
            UserInfoEngine.Instance.SetSettingDebounced(this.preferenceKey, pageId);
        } catch {
            /* preferences simply do not persist */
        }
    }

    public override async GetResourceDisplayName(_data: ResourceData): Promise<string> {
        return this.sectionTitle;
    }

    public override async GetResourceIconClass(_data: ResourceData): Promise<string> {
        return this.sectionIcon;
    }

    protected abstract get sectionTitle(): string;
    protected abstract get sectionIcon(): string;

    public override ngOnDestroy(): void {
        for (const ref of this.mounted.values()) {
            ref.destroy();
        }
        this.mounted.clear();
        super.ngOnDestroy?.();
    }
}

/* ────────────────────────────────────────────────────────────────────────────
 * Orders
 * ──────────────────────────────────────────────────────────────────────────── */

/**
 * The Orders tab — take an order, then work the ones you have.
 *
 * Default tab of the application, because taking an order is the job most people
 * open this app to do.
 */
@RegisterClass(BaseResourceComponent, 'OrdersSectionResource')
@Component({
    selector: 'mjo-orders-section',
    standalone: true,
    imports: [MJButtonDirective, CommonModule, MJOSectionShellComponent, MJBadgeComponent, MJAlertComponent],
    template: `
        <mjo-section-shell
            Title="Orders"
            Icon="fa-solid fa-file-invoice-dollar"
            Subtitle="Orders, fulfillment and returns"
            [NavSections]="NavSections"
            [ActivePageId]="ActivePageId"
            [Loading]="IsLoading"
            [Error]="LoadError"
            (PageSelected)="OnPageSelected($event)">

            <div meta>
                @if (LoadedAtDisplay) {
                    <mj-badge Tone="neutral" Variant="outline" Size="sm" title="When this screen last read the database">
                        as of {{ LoadedAtDisplay }}
                    </mj-badge>
                }
            </div>

            <div actions>
                <button
                    type="button"
                    mjButton variant="outline"
                    (click)="RefreshActivePage()"
                    aria-label="Refresh this page">
                    <i class="fa-solid fa-arrow-rotate-right" aria-hidden="true"></i>
                </button>
                @if (primaryAction; as action) {
                    <button type="button" mjButton variant="primary" (click)="StartPrimary()">
                        <i [class]="action.Icon" aria-hidden="true"></i> {{ action.Label }}
                    </button>
                }
            </div>
            <ng-container #pageHost />
        </mjo-section-shell>

        <!--
          The refusal banner lives at the SECTION, not on a page: both fast entry and
          the full editor confirm, and the message must survive the rail switch
          between them.

          position:fixed is load-bearing here, not styling. The old pre-flight rendered
          as a plain block at the end of this template, so on a scrolled page it
          appeared BELOW THE FOLD — refusals reached the user only because the banner
          was fixed and successes never did. Whatever replaces this must stay pinned.
        -->
        @if (ConfirmError) {
            <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" class="mjo-section__confirm-error" role="alert">
<strong>Nothing was confirmed.</strong> {{ ConfirmError }}
            </mj-alert>
        }
    `,
    styles: [
        `
            .mjo-section__confirm-error {
                position: fixed; left: 50%; bottom: var(--mj-space-6);
                transform: translateX(-50%); z-index: 60; max-width: 560px;
            }
        `,
    ],
})
export class OrdersSectionResource extends MJOSectionBaseComponent {
    /** Taking an order is what someone arrives at this section to do. */
    protected override get primaryAction() {
        return { Label: 'New order', Icon: 'fa-solid fa-plus', PageId: 'list' };
    }

    public override StartPrimary(): void {
        this.navigationService.OpenNewEntityRecord(MJO_ENTITIES.OrderHeader);
    }

    protected get subPages(): OrdersSubPage[] {
        return ORDERS_SUB_PAGES;
    }
    protected get preferenceKey(): string {
        return 'mjOrders.section.orders.page';
    }
    protected get sectionTitle(): string {
        return 'Orders';
    }
    protected get sectionIcon(): string {
        return 'fa-solid fa-file-invoice-dollar';
    }

    /**
     * Dashboard, list, fulfillment, and returns. New/existing orders open as
     * Explorer record tabs via NavigationService, not as rail pages.
     */
    protected resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null {
        switch (pageId) {
            case 'list':
                return MJOOrdersListPageComponent;
            case 'dashboard':
                return MJOOrdersDashboardPageComponent;
            case 'fulfillment':
                return MJOFulfillmentPageComponent;
            case 'returns':
                return MJOReturnPageComponent;
            default:
                return null;
        }
    }
}

/* ────────────────────────────────────────────────────────────────────────────
 * Payments
 * ──────────────────────────────────────────────────────────────────────────── */

/** The Payments tab — take the cash, and say what it settles. */
@RegisterClass(BaseResourceComponent, 'PaymentsSectionResource')
@Component({
    selector: 'mjo-payments-section',
    standalone: true,
    imports: [MJButtonDirective, CommonModule, MJOSectionShellComponent, MJBadgeComponent],
    template: `
        <mjo-section-shell
            Title="Payments"
            Icon="fa-solid fa-money-check-dollar"
            Subtitle="Payments, refunds and account credits"
            [NavSections]="NavSections"
            [ActivePageId]="ActivePageId"
            [Loading]="IsLoading"
            [Error]="LoadError"
            (PageSelected)="OnPageSelected($event)">

            <div meta>
                @if (LoadedAtDisplay) {
                    <mj-badge Tone="neutral" Variant="outline" Size="sm" title="When this screen last read the database">
                        as of {{ LoadedAtDisplay }}
                    </mj-badge>
                }
            </div>

            <div actions>
                <button
                    type="button"
                    mjButton variant="outline"
                    (click)="RefreshActivePage()"
                    aria-label="Refresh this page">
                    <i class="fa-solid fa-arrow-rotate-right" aria-hidden="true"></i>
                </button>
                @if (primaryAction; as action) {
                    <button type="button" mjButton variant="primary" (click)="StartPrimary()">
                        <i [class]="action.Icon" aria-hidden="true"></i> {{ action.Label }}
                    </button>
                }
            </div>
            <ng-container #pageHost />
        </mjo-section-shell>
    `,
})
export class PaymentsSectionResource extends MJOSectionBaseComponent {
    protected override get primaryAction() {
        return { Label: 'New payment', Icon: 'fa-solid fa-plus', EntityName: MJO_ENTITIES.PaymentHeader };
    }

    protected get subPages(): OrdersSubPage[] {
        return PAYMENTS_SUB_PAGES;
    }
    protected get preferenceKey(): string {
        return 'mjOrders.section.payments.page';
    }
    protected get sectionTitle(): string {
        return 'Payments';
    }
    protected get sectionIcon(): string {
        return 'fa-solid fa-money-check-dollar';
    }
    protected resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null {
        switch (pageId) {
            case 'list':
                return MJOPaymentsListPageComponent;
            case 'dashboard':
                return MJOPaymentsDashboardPageComponent;
            case 'refund':
                return MJORefundPageComponent;
            case 'credit':
                return MJOAccountCreditPageComponent;
            default:
                return null;
        }
    }
}

/* ────────────────────────────────────────────────────────────────────────────
 * Receivables
 * ──────────────────────────────────────────────────────────────────────────── */

/**
 * The Receivables tab — A/R and collections.
 *
 * Its own section rather than a "Reports" folder: aging and billing are
 * operational work with worklists and actions, and filing them under Reports
 * would tell the accounting team their work is read-only. Subscriptions and
 * renewals have their own tab (below).
 */
@RegisterClass(BaseResourceComponent, 'ReceivablesSectionResource')
@Component({
    selector: 'mjo-receivables-section',
    standalone: true,
    imports: [MJButtonDirective, CommonModule, MJOSectionShellComponent, MJBadgeComponent],
    template: `
        <mjo-section-shell
            Title="Receivables"
            Icon="fa-solid fa-chart-column"
            Subtitle="Customer balances, aging and collections"
            [NavSections]="NavSections"
            [ActivePageId]="ActivePageId"
            [Loading]="IsLoading"
            [Error]="LoadError"
            (PageSelected)="OnPageSelected($event)">

            <div meta>
                @if (LoadedAtDisplay) {
                    <mj-badge Tone="neutral" Variant="outline" Size="sm" title="When this screen last read the database">
                        as of {{ LoadedAtDisplay }}
                    </mj-badge>
                }
            </div>

            <div actions>
                <button
                    type="button"
                    mjButton variant="outline"
                    (click)="RefreshActivePage()"
                    aria-label="Refresh this page">
                    <i class="fa-solid fa-arrow-rotate-right" aria-hidden="true"></i>
                </button>
                @if (primaryAction; as action) {
                    <button type="button" mjButton variant="primary" (click)="StartPrimary()">
                        <i [class]="action.Icon" aria-hidden="true"></i> {{ action.Label }}
                    </button>
                }
            </div>
            <ng-container #pageHost />
        </mjo-section-shell>
    `,
})
export class ReceivablesSectionResource extends MJOSectionBaseComponent {
    protected get subPages(): OrdersSubPage[] {
        return RECEIVABLES_SUB_PAGES;
    }
    protected get preferenceKey(): string {
        return 'mjOrders.section.receivables.page';
    }
    /** `?customer=` is Customer A/R's: a link to a customer opens that page. */
    protected override pageForAddress(params: Record<string, string>): string | null {
        return params['customer'] ? 'aging' : null;
    }
    protected override get pageAddressKeys(): string[] {
        return ['customer'];
    }
    protected get sectionTitle(): string {
        return 'Receivables';
    }
    protected get sectionIcon(): string {
        return 'fa-solid fa-chart-column';
    }
    protected resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null {
        switch (pageId) {
            case 'overdue':
                return MJOOverduePageComponent;
            case 'billing':
                return MJOBillingPageComponent;
            case 'invoicing-queue':
                return MJOExternalInvoicingQueuePageComponent;
            case 'progress':
                return MJOProgressPageComponent;
            case 'aging':
                return MJOCustomerARPageComponent;
            default:
                return null;
        }
    }
}

/* ────────────────────────────────────────────────────────────────────────────
 * Subscriptions
 * ──────────────────────────────────────────────────────────────────────────── */

/**
 * The Subscriptions tab — what ends soon, what renews, and the full register.
 *
 * Its own tab rather than a page on the Receivables rail: accounting and the
 * product teams both work renewals, from different sides, and neither of them
 * would look for a worklist with an action under "Receivables".
 */
@RegisterClass(BaseResourceComponent, 'SubscriptionsSectionResource')
@Component({
    selector: 'mjo-subscriptions-section',
    standalone: true,
    imports: [MJButtonDirective, CommonModule, MJOSectionShellComponent, MJBadgeComponent],
    template: `
        <mjo-section-shell
            Title="Subscriptions"
            Icon="fa-solid fa-rotate"
            Subtitle="Renewals, auto-renew and the subscription register"
            [NavSections]="NavSections"
            [ActivePageId]="ActivePageId"
            [Loading]="IsLoading"
            [Error]="LoadError"
            (PageSelected)="OnPageSelected($event)">

            <div meta>
                @if (LoadedAtDisplay) {
                    <mj-badge Tone="neutral" Variant="outline" Size="sm" title="When this screen last read the database">
                        as of {{ LoadedAtDisplay }}
                    </mj-badge>
                }
            </div>

            <div actions>
                <button
                    type="button"
                    mjButton variant="outline"
                    (click)="RefreshActivePage()"
                    aria-label="Refresh this page">
                    <i class="fa-solid fa-arrow-rotate-right" aria-hidden="true"></i>
                </button>
                @if (primaryAction; as action) {
                    <button type="button" mjButton variant="primary" (click)="StartPrimary()">
                        <i [class]="action.Icon" aria-hidden="true"></i> {{ action.Label }}
                    </button>
                }
            </div>
            <ng-container #pageHost />
        </mjo-section-shell>
    `,
})
export class SubscriptionsSectionResource extends MJOSectionBaseComponent {
    protected get subPages(): OrdersSubPage[] {
        return SUBSCRIPTIONS_SUB_PAGES;
    }
    protected get preferenceKey(): string {
        return 'mjOrders.section.subscriptions.page';
    }
    protected get sectionTitle(): string {
        return 'Subscriptions';
    }
    protected get sectionIcon(): string {
        return 'fa-solid fa-rotate';
    }
    protected resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null {
        switch (pageId) {
            case 'renewals':
                return MJORenewalsPageComponent;
            case 'list':
                return MJOSubscriptionsPageComponent;
            case 'standing-orders':
                return MJOStandingOrdersPageComponent;
            default:
                return null;
        }
    }
}

/* ────────────────────────────────────────────────────────────────────────────
 * Catalog
 * ──────────────────────────────────────────────────────────────────────────── */

/**
 * The Catalog tab — where the behaviour every order inherits is configured.
 *
 * Product type decides revenue recognition, taxability, fulfillment and
 * recurrence, so this is the section that makes the order screens correct by
 * default instead of asking the user to restate it per line.
 */
@RegisterClass(BaseResourceComponent, 'CatalogSectionResource')
@Component({
    selector: 'mjo-catalog-section',
    standalone: true,
    imports: [MJButtonDirective, CommonModule, MJOSectionShellComponent, MJBadgeComponent],
    template: `
        <mjo-section-shell
            Title="Catalog"
            Icon="fa-solid fa-box-open"
            Subtitle="Products, pricing, promotions, charges and tax"
            [NavSections]="NavSections"
            [ActivePageId]="ActivePageId"
            [Loading]="IsLoading"
            [Error]="LoadError"
            (PageSelected)="OnPageSelected($event)">

            <div meta>
                @if (LoadedAtDisplay) {
                    <mj-badge Tone="neutral" Variant="outline" Size="sm" title="When this screen last read the database">
                        as of {{ LoadedAtDisplay }}
                    </mj-badge>
                }
            </div>

            <div actions>
                <button
                    type="button"
                    mjButton variant="outline"
                    (click)="RefreshActivePage()"
                    aria-label="Refresh this page">
                    <i class="fa-solid fa-arrow-rotate-right" aria-hidden="true"></i>
                </button>
                @if (primaryAction; as action) {
                    <button type="button" mjButton variant="primary" (click)="StartPrimary()">
                        <i [class]="action.Icon" aria-hidden="true"></i> {{ action.Label }}
                    </button>
                }
            </div>
            <ng-container #pageHost />
        </mjo-section-shell>
    `,
})
export class CatalogSectionResource extends MJOSectionBaseComponent {
    protected get subPages(): OrdersSubPage[] {
        return CATALOG_SUB_PAGES;
    }
    protected get preferenceKey(): string {
        return 'mjOrders.section.catalog.page';
    }
    protected get sectionTitle(): string {
        return 'Catalog';
    }
    protected get sectionIcon(): string {
        return 'fa-solid fa-box-open';
    }
    protected resolvePage(pageId: string): Type<MJOOrdersPageInstance> | null {
        switch (pageId) {
            case 'products':
                return MJOProductsPageComponent;
            case 'charges':
                return MJOChargesTaxPageComponent;
            case 'pricing':
                return MJOPricingPageComponent;
            case 'promotions':
                return MJOPromotionsPageComponent;
            default:
                return null;
        }
    }
}
