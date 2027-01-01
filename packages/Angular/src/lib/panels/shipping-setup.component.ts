/**
 * @fileoverview `orders-shipping-setup-panel` — L2 standalone component displaying:
 *   1. The out-of-the-box Shipping Providers catalog (`FedEx`, `UPS`, `USPS`, `DHL Express`, `EasyPost`, `Manual`)
 *   2. Multi-account per-company/carrier Priority & effective schedule window resolution (`StartsAt`/`EndsAt`)
 *
 * Follows `docs/ui-architecture.md` & the 5-rule performance standard:
 *   - Reads cached `OrdersEngine.Instance.ShippingProviders` & `ShippingProviderAccounts` (Rule 1)
 *   - Zero data-access service layer; `--mj-*` design tokens exclusively
 */
import { ChangeDetectionStrategy, ChangeDetectorRef, Component, EventEmitter, Input, OnChanges, OnInit, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import {
    LoadOrdersEngine,
    OrdersEngine,
    type mjBizAppsOrdersShippingProviderAccountEntity,
    type mjBizAppsOrdersShippingProviderEntity,
} from '@mj-biz-apps/orders-entities';

export type ShippingSetupViewMode = 'catalog' | 'accounts' | 'all';

export interface RankedShippingAccountRow {
    Account: mjBizAppsOrdersShippingProviderAccountEntity;
    ProviderCode: string;
    ProviderName: string;
    CompanyLabel: string;
    CredentialLabel: string;
    WindowState: 'Active' | 'Scheduled' | 'Expired' | 'Inactive';
    IsWinningAccount: boolean;
    EffectiveRank: number | null;
}

function toTimestamp(val: Date | string | null | undefined): number | null {
    if (!val) return null;
    const d = val instanceof Date ? val : new Date(val);
    return Number.isNaN(d.getTime()) ? null : d.getTime();
}

/**
 * Pure mirror of `ShippingAccountSelector`: classifies each account's schedule window
 * (`StartsAt <= asOf < EndsAt`) and ranks eligible Active accounts per `(CompanyID, ShippingProviderID)`
 * by `IsDefault DESC, Priority ASC, Name ASC`.
 */
export function RankShippingAccountsForCompany(
    accounts: readonly mjBizAppsOrdersShippingProviderAccountEntity[],
    providers: readonly mjBizAppsOrdersShippingProviderEntity[],
    asOf: Date,
    companyId: string | null = null,
    companiesById: Record<string, string> = {},
    credentialsById: Record<string, string> = {},
): RankedShippingAccountRow[] {
    const asOfMs = asOf.getTime();
    const providerMap = new Map(providers.map((p) => [p.ID.toLowerCase(), p]));
    const filtered = companyId
        ? accounts.filter((a) => a.CompanyID.toLowerCase() === companyId.toLowerCase())
        : [...accounts];

    const classify = (a: mjBizAppsOrdersShippingProviderAccountEntity): RankedShippingAccountRow['WindowState'] => {
        if (a.Status !== 'Active') return 'Inactive';
        const startMs = toTimestamp(a.StartsAt);
        const endMs = toTimestamp(a.EndsAt);
        if (startMs != null && asOfMs < startMs) return 'Scheduled';
        if (endMs != null && asOfMs >= endMs) return 'Expired';
        return 'Active';
    };

    const sorted = [...filtered].sort((a, b) => {
        const provA = providerMap.get(a.ShippingProviderID.toLowerCase())?.Name ?? '';
        const provB = providerMap.get(b.ShippingProviderID.toLowerCase())?.Name ?? '';
        if (a.CompanyID !== b.CompanyID) return a.CompanyID.localeCompare(b.CompanyID);
        if (provA !== provB) return provA.localeCompare(provB);
        const aElig = classify(a) === 'Active' ? 0 : 1;
        const bElig = classify(b) === 'Active' ? 0 : 1;
        if (aElig !== bElig) return aElig - bElig;
        if (Boolean(a.IsDefault) !== Boolean(b.IsDefault)) return a.IsDefault ? -1 : 1;
        if ((a.Priority ?? 100) !== (b.Priority ?? 100)) return (a.Priority ?? 100) - (b.Priority ?? 100);
        return (a.Name ?? '').localeCompare(b.Name ?? '');
    });

    const rankCounters = new Map<string, number>();
    return sorted.map((acct) => {
        const prov = providerMap.get(acct.ShippingProviderID.toLowerCase());
        const state = classify(acct);
        const groupKey = `${acct.CompanyID.toLowerCase()}::${acct.ShippingProviderID.toLowerCase()}`;
        let rank: number | null = null;
        if (state === 'Active') {
            rank = (rankCounters.get(groupKey) ?? 0) + 1;
            rankCounters.set(groupKey, rank);
        }
        return {
            Account: acct,
            ProviderCode: prov?.Code ?? 'Unknown',
            ProviderName: prov?.Name ?? acct.ShippingProvider ?? 'Unknown',
            CompanyLabel: companiesById[acct.CompanyID] ?? acct.Company ?? acct.CompanyID,
            CredentialLabel: acct.CredentialID
                ? (credentialsById[acct.CredentialID] ?? acct.Credential ?? 'MJ Credential Linked')
                : 'No Credentials (Manual)',
            WindowState: state,
            IsWinningAccount: rank === 1,
            EffectiveRank: rank,
        };
    });
}

@Component({
    selector: 'orders-shipping-setup-panel',
    standalone: true,
    imports: [CommonModule],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <div class="mjo-ship-setup" data-testid="shipping-setup-panel">
            @if (Mode === 'catalog' || Mode === 'all') {
                <section class="mjo-ship-card" data-testid="shipping-provider-catalog">
                    <header class="mjo-ship-head">
                        <div>
                            <h2 class="mjo-ship-title">Shipping Providers Catalog</h2>
                            <p class="mjo-ship-sub">
                                Out-of-the-box carrier drivers shipped with BizApps Orders. Carrier secrets live in
                                <strong>MJ: Credentials</strong> — never in <code>ConfigJSON</code>.
                            </p>
                        </div>
                        <span class="mjo-ship-pill mjo-ship-pill--info">
                            {{ Providers.length }} OOTB Carriers · Zero Accounting JEs (D15)
                        </span>
                    </header>

                    <div class="mjo-ship-grid">
                        @for (p of Providers; track p.ID) {
                            <article class="mjo-carrier-card" [attr.data-carrier]="p.Code" data-testid="shipping-provider-card">
                                <div class="mjo-carrier-top">
                                    <div class="mjo-carrier-ident">
                                        <span class="mjo-carrier-icon" aria-hidden="true">
                                            <i [class]="CarrierIcon(p.Code)"></i>
                                        </span>
                                        <div>
                                            <h3 class="mjo-carrier-name">{{ p.Name }}</h3>
                                            <span class="mjo-carrier-code">{{ p.Code }} · #{{ p.Sequence }}</span>
                                        </div>
                                    </div>
                                    <span class="mjo-ship-pill" [class.mjo-ship-pill--ok]="p.IsActive" [class.mjo-ship-pill--muted]="!p.IsActive">
                                        {{ p.IsActive ? 'Active' : 'Inactive' }}
                                    </span>
                                </div>

                                <p class="mjo-carrier-desc">{{ p.Description || CarrierSummary(p.Code) }}</p>

                                <div class="mjo-carrier-caps">
                                    <span class="mjo-cap" [class.is-on]="p.SupportsLabels">
                                        <i class="fa-solid" [class.fa-check]="p.SupportsLabels" [class.fa-minus]="!p.SupportsLabels"></i>
                                        Labels
                                    </span>
                                    <span class="mjo-cap" [class.is-on]="p.SupportsVoid">
                                        <i class="fa-solid" [class.fa-check]="p.SupportsVoid" [class.fa-minus]="!p.SupportsVoid"></i>
                                        Void
                                    </span>
                                    <span class="mjo-cap" [class.is-on]="p.SupportsWebhooks">
                                        <i class="fa-solid" [class.fa-check]="p.SupportsWebhooks" [class.fa-minus]="!p.SupportsWebhooks"></i>
                                        Webhooks
                                    </span>
                                    <span class="mjo-cap" [class.is-on]="p.SupportsAddressValidation">
                                        <i class="fa-solid" [class.fa-check]="p.SupportsAddressValidation" [class.fa-minus]="!p.SupportsAddressValidation"></i>
                                        Address Check
                                    </span>
                                </div>

                                <footer class="mjo-carrier-foot">
                                    <span class="mjo-carrier-cred" [class.is-manual]="!p.CredentialTypeID">
                                        <i class="fa-solid" [class.fa-key]="!!p.CredentialTypeID" [class.fa-clipboard-check]="!p.CredentialTypeID"></i>
                                        {{ p.CredentialTypeID ? (p.CredentialType || 'MJ: Credential Type Linked') : 'No Credential Required' }}
                                    </span>
                                    @if (p.TrackingUrlTemplate) {
                                        <span class="mjo-carrier-tpl" [title]="p.TrackingUrlTemplate">
                                            {{ ShortTemplate(p.TrackingUrlTemplate) }}
                                        </span>
                                    }
                                </footer>
                            </article>
                        }
                    </div>
                </section>
            }

            @if (Mode === 'accounts' || Mode === 'all') {
                <section class="mjo-ship-card" data-testid="shipping-multi-account-priority">
                    <header class="mjo-ship-head">
                        <div>
                            <h2 class="mjo-ship-title">Multi-Account Priority &amp; Effective Schedule Windows</h2>
                            <p class="mjo-ship-sub">
                                <code>ShippingAccountSelector</code> filters <code>Status = Active</code> with
                                <code>StartsAt &lt;= asOf &lt; EndsAt</code>, then sorts by
                                <code>IsDefault DESC, Priority ASC, Name ASC</code>.
                            </p>
                        </div>
                        <span class="mjo-ship-pill mjo-ship-pill--info" data-testid="shipping-asof-badge">
                            Evaluated as of {{ FormatDate(EffectiveAsOf) }}
                        </span>
                    </header>

                    <div class="mjo-table-wrap">
                        <table class="mjo-acct-table">
                            <thead>
                                <tr>
                                    <th>Account</th>
                                    <th>Company &amp; Carrier</th>
                                    <th>Priority / Default</th>
                                    <th>Effective Window</th>
                                    <th>Mode &amp; Credential</th>
                                    <th>Quota &amp; Format</th>
                                    <th>Resolution</th>
                                </tr>
                            </thead>
                            <tbody>
                                @for (row of RankedAccounts; track row.Account.ID) {
                                    <tr
                                        [class.is-winner]="row.IsWinningAccount"
                                        [class.is-dim]="row.WindowState !== 'Active'"
                                        class="is-clickable"
                                        (click)="AccountOpened.emit(row.Account.ID)"
                                        data-testid="shipping-account-row">
                                        <td>
                                            <div class="mjo-cell-main">{{ row.Account.Name }}</div>
                                            <div class="mjo-cell-sub">Acct #{{ row.Account.CarrierAccountNumber || '—' }} · {{ row.Account.DefaultServiceLevel || 'Any service' }}</div>
                                        </td>
                                        <td>
                                            <div class="mjo-cell-main">{{ row.CompanyLabel }}</div>
                                            <div class="mjo-cell-sub">{{ row.ProviderName }} ({{ row.ProviderCode }})</div>
                                        </td>
                                        <td>
                                            <span class="mjo-priority-chip">P{{ row.Account.Priority }}</span>
                                            @if (row.Account.IsDefault) {
                                                <span class="mjo-ship-pill mjo-ship-pill--info">Default</span>
                                            }
                                        </td>
                                        <td>
                                            <div class="mjo-cell-main">{{ FormatWindow(row.Account.StartsAt, row.Account.EndsAt) }}</div>
                                            <div class="mjo-cell-sub">Status: {{ row.Account.Status }}</div>
                                        </td>
                                        <td>
                                            <span class="mjo-ship-pill" [class.mjo-ship-pill--ok]="row.Account.IsLiveMode" [class.mjo-ship-pill--warn]="!row.Account.IsLiveMode">
                                                {{ row.Account.IsLiveMode ? 'Live' : 'Sandbox' }}
                                            </span>
                                            <div class="mjo-cell-sub">{{ row.CredentialLabel }}</div>
                                        </td>
                                        <td>
                                            <div class="mjo-cell-main">
                                                {{ row.Account.WeeklyLabelLimit != null ? row.Account.WeeklyLabelLimit + ' / wk' : 'Unlimited' }}
                                            </div>
                                            <div class="mjo-cell-sub">{{ row.Account.LabelFormat }}</div>
                                        </td>
                                        <td>
                                            @if (row.IsWinningAccount) {
                                                <span class="mjo-ship-pill mjo-ship-pill--ok" data-testid="shipping-winning-badge">
                                                    Selected (#1)
                                                </span>
                                            } @else if (row.WindowState === 'Active') {
                                                <span class="mjo-ship-pill mjo-ship-pill--muted">
                                                    Fallback (#{{ row.EffectiveRank }})
                                                </span>
                                            } @else {
                                                <span class="mjo-ship-pill mjo-ship-pill--warn">
                                                    {{ row.WindowState }}
                                                </span>
                                            }
                                        </td>
                                    </tr>
                                }
                            </tbody>
                        </table>
                    </div>
                </section>
            }
        </div>
    `,
    styles: [
        `
            .mjo-ship-setup {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                color: var(--mj-text-primary);
            }
            .mjo-ship-card {
                background: var(--mj-bg-surface-card, var(--mj-bg-surface));
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-lg, 12px);
                padding: var(--mj-space-4, 16px) var(--mj-space-5, 20px);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
            }
            .mjo-ship-head {
                display: flex;
                justify-content: space-between;
                align-items: flex-start;
                gap: var(--mj-space-3, 12px);
                flex-wrap: wrap;
                border-bottom: 1px solid var(--mj-border-subtle);
                padding-bottom: var(--mj-space-3, 12px);
            }
            .mjo-ship-title {
                margin: 0;
                font-size: var(--mj-text-lg, 18px);
                font-weight: var(--mj-font-bold, 700);
                color: var(--mj-text-primary);
            }
            .mjo-ship-sub {
                margin: 4px 0 0;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
            }
            .mjo-ship-pill {
                display: inline-flex;
                align-items: center;
                gap: 4px;
                padding: 3px 10px;
                border-radius: var(--mj-radius-full, 999px);
                font-size: var(--mj-text-xs, 12px);
                font-weight: 600;
                white-space: nowrap;
            }
            .mjo-ship-pill--ok {
                background: var(--mj-status-success-bg, #ecfdf5);
                color: var(--mj-status-success-text, var(--mj-status-success, #047857));
                border: 1px solid var(--mj-status-success-border, #a7f3d0);
            }
            .mjo-ship-pill--info {
                background: var(--mj-status-info-bg, #eff6ff);
                color: var(--mj-status-info-text, var(--mj-brand-primary, #1d4ed8));
                border: 1px solid var(--mj-status-info-border, #bfdbfe);
            }
            .mjo-ship-pill--warn {
                background: var(--mj-status-warning-bg, #fffbeb);
                color: var(--mj-status-warning-text, var(--mj-status-warning, #b45309));
                border: 1px solid var(--mj-status-warning-border, #fde68a);
            }
            .mjo-ship-pill--muted {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-secondary);
                border: 1px solid var(--mj-border-subtle);
            }
            .mjo-ship-grid {
                display: grid;
                grid-template-columns: repeat(3, minmax(0, 1fr));
                gap: var(--mj-space-3, 12px);
            }
            .mjo-carrier-card {
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md, 8px);
                padding: var(--mj-space-3, 12px) var(--mj-space-4, 16px);
                background: var(--mj-bg-surface);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
            }
            .mjo-carrier-top {
                display: flex;
                justify-content: space-between;
                align-items: flex-start;
                gap: 8px;
            }
            .mjo-carrier-ident {
                display: flex;
                align-items: center;
                gap: 10px;
            }
            .mjo-carrier-icon {
                width: 34px;
                height: 34px;
                border-radius: var(--mj-radius-md, 8px);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-brand-primary);
                display: grid;
                place-items: center;
                font-size: 15px;
                flex: 0 0 auto;
            }
            .mjo-carrier-name {
                margin: 0;
                font-size: var(--mj-text-sm, 14px);
                font-weight: 700;
            }
            .mjo-carrier-code {
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
                font-family: var(--mj-font-family-mono, monospace);
            }
            .mjo-carrier-desc {
                margin: 0;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
                line-height: 1.45;
                min-height: 34px;
            }
            .mjo-carrier-caps {
                display: flex;
                flex-wrap: wrap;
                gap: 6px;
            }
            .mjo-cap {
                display: inline-flex;
                align-items: center;
                gap: 4px;
                padding: 2px 8px;
                border-radius: var(--mj-radius-sm, 6px);
                font-size: 11px;
                font-weight: 600;
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-muted);
            }
            .mjo-cap.is-on {
                background: var(--mj-status-success-bg, #ecfdf5);
                color: var(--mj-status-success-text, #047857);
            }
            .mjo-carrier-foot {
                margin-top: auto;
                padding-top: 8px;
                border-top: 1px solid var(--mj-border-subtle);
                display: flex;
                justify-content: space-between;
                align-items: center;
                gap: 8px;
                font-size: 11px;
                color: var(--mj-text-secondary);
            }
            .mjo-carrier-cred {
                display: inline-flex;
                align-items: center;
                gap: 5px;
                font-weight: 500;
            }
            .mjo-carrier-cred.is-manual {
                color: var(--mj-text-muted);
            }
            .mjo-carrier-tpl {
                font-family: var(--mj-font-family-mono, monospace);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
                max-width: 150px;
            }
            .mjo-table-wrap {
                overflow-x: auto;
            }
            .mjo-acct-table {
                width: 100%;
                border-collapse: collapse;
                font-size: var(--mj-text-xs, 12px);
            }
            .mjo-acct-table th,
            .mjo-acct-table td {
                text-align: left;
                padding: 10px 12px;
                border-bottom: 1px solid var(--mj-border-subtle);
                vertical-align: middle;
            }
            .mjo-acct-table thead th {
                font-size: 11px;
                text-transform: uppercase;
                letter-spacing: 0.05em;
                color: var(--mj-text-muted);
                background: var(--mj-bg-surface-sunken);
            }
            .mjo-acct-table tr.is-winner {
                background: color-mix(in srgb, var(--mj-status-success-bg, #ecfdf5) 55%, var(--mj-bg-surface));
            }
            .mjo-acct-table tr.is-dim {
                opacity: 0.72;
            }
            .mjo-acct-table tr.is-clickable {
                cursor: pointer;
            }
            .mjo-acct-table tr.is-clickable:hover {
                background: var(--mj-bg-surface-hover, var(--mj-bg-surface-sunken));
            }
            .mjo-cell-main {
                font-weight: 600;
                color: var(--mj-text-primary);
            }
            .mjo-cell-sub {
                font-size: 11px;
                color: var(--mj-text-muted);
                margin-top: 2px;
            }
            .mjo-priority-chip {
                display: inline-block;
                padding: 2px 7px;
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface-sunken);
                border: 1px solid var(--mj-border-default);
                font-family: var(--mj-font-family-mono, monospace);
                font-weight: 700;
                margin-right: 6px;
            }
            @media (max-width: 960px) {
                .mjo-ship-grid {
                    grid-template-columns: repeat(2, minmax(0, 1fr));
                }
            }
        `,
    ],
})
export class BizAppsShippingSetupComponent implements OnInit, OnChanges {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input() Mode: ShippingSetupViewMode = 'all';
    @Input() CompanyID: string | null = null;
    @Input() AsOfDate: Date | string | null = null;
    @Input() Provider: IMetadataProvider | null = null;
    @Input() CompaniesByID: Record<string, string> = {};
    @Input() CredentialsByID: Record<string, string> = {};
    @Input() ProvidersInput: readonly mjBizAppsOrdersShippingProviderEntity[] | null = null;
    @Input() AccountsInput: readonly mjBizAppsOrdersShippingProviderAccountEntity[] | null = null;
    @Output() AccountOpened = new EventEmitter<string>();

    public Providers: mjBizAppsOrdersShippingProviderEntity[] = [];
    public RankedAccounts: RankedShippingAccountRow[] = [];

    public get EffectiveAsOf(): Date {
        if (!this.AsOfDate) return new Date();
        return this.AsOfDate instanceof Date ? this.AsOfDate : new Date(this.AsOfDate);
    }

    public async ngOnInit(): Promise<void> {
        if (!this.ProvidersInput || !this.AccountsInput) {
            const provider = this.Provider ?? Metadata.Provider;
            if (provider) {
                await LoadOrdersEngine(provider, provider.CurrentUser);
            }
        }
        this.rebuild();
    }

    public ngOnChanges(): void {
        this.rebuild();
    }

    private rebuild(): void {
        const providers = this.ProvidersInput ?? OrdersEngine.Instance.ShippingProviders ?? [];
        const accounts = this.AccountsInput ?? OrdersEngine.Instance.ShippingProviderAccounts ?? [];
        this.Providers = [...providers].sort((a, b) => (a.Sequence ?? 0) - (b.Sequence ?? 0));
        this.RankedAccounts = RankShippingAccountsForCompany(
            accounts,
            this.Providers,
            this.EffectiveAsOf,
            this.CompanyID,
            this.CompaniesByID,
            this.CredentialsByID,
        );
        this.cdr.markForCheck();
    }

    public CarrierIcon(code: string): string {
        switch (code) {
            case 'FedEx': return 'fa-solid fa-box-open';
            case 'UPS': return 'fa-solid fa-truck';
            case 'USPS': return 'fa-solid fa-envelope-open-text';
            case 'DHLExpress': return 'fa-solid fa-plane-departure';
            case 'EasyPost': return 'fa-solid fa-layer-group';
            default: return 'fa-solid fa-clipboard-list';
        }
    }

    public CarrierSummary(code: string): string {
        switch (code) {
            case 'FedEx': return 'OAuth2 Ship v1, Track v1, LookupByReference orphan adoption, and HMAC-SHA256 webhooks.';
            case 'UPS': return 'OAuth2 Shipping v2403, Track v1, address validation, and poll-verified Track Alert webhooks.';
            case 'USPS': return 'OAuth2 + Payment Auth Token Labels v3, Tracking v3, and DPV ZIP+4 address validation.';
            case 'DHLExpress': return 'MyDHL Express international shipping, Unified Tracking API, and serviceability checks.';
            case 'EasyPost': return '100+ BYO carriers (Canada Post, Purolator, regional), LookupByReference & HMAC webhooks.';
            case 'Manual': return 'Hand-entered tracking numbers, local cancel/void, and Orders.RecordShipmentEvent milestones.';
            default: return 'Configured carrier shipping provider.';
        }
    }

    public ShortTemplate(tpl: string): string {
        return tpl.replace(/^https?:\/\//, '');
    }

    public FormatDate(val: Date | string | null | undefined): string {
        if (!val) return 'Open';
        const d = val instanceof Date ? val : new Date(val);
        return Number.isNaN(d.getTime()) ? 'Open' : d.toISOString().slice(0, 10);
    }

    public FormatWindow(start: Date | string | null | undefined, end: Date | string | null | undefined): string {
        return `${this.FormatDate(start)} → ${this.FormatDate(end)}`;
    }
}
