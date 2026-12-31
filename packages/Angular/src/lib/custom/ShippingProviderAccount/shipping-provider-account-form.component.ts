/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Shipping Provider Accounts`.
 *
 * Binds directly to `mjBizAppsOrdersShippingProviderAccountEntity` and reads the cached carrier
 * catalog from `OrdersEngine.Instance.ShippingProviders` (Rule 1). Zero data-access service layer;
 * all styling uses `--mj-*` tokens.
 */
import { ChangeDetectionStrategy, Component, OnInit } from '@angular/core';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import { Metadata } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    type mjBizAppsOrdersShippingProviderAccountEntity,
    type mjBizAppsOrdersShippingProviderEntity,
} from '@mj-biz-apps/orders-entities';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Shipping Provider Accounts', 2)
@Component({
    standalone: false,
    selector: 'bizapps-shipping-provider-account-form',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        @if (record) {
            <div class="mjo-spa-form" data-testid="shipping-provider-account-form">
                <header class="mjo-spa-header">
                    <div>
                        <h2 class="mjo-spa-title">{{ record.Name || 'New Shipping Provider Account' }}</h2>
                        <p class="mjo-spa-sub">
                            Carrier secrets are stored encrypted in <strong>MJ: Credentials</strong> and referenced via
                            Credential ID — never stored in Config JSON.
                        </p>
                    </div>
                    <span class="mjo-spa-badge" [attr.data-status]="record.Status">{{ record.Status }}</span>
                </header>

                <div class="mjo-spa-grid">
                    <label class="mjo-spa-field">
                        <span>Account Name</span>
                        <input type="text" [(ngModel)]="record.Name" [disabled]="!EditMode" data-testid="spa-name-input" />
                    </label>

                    <label class="mjo-spa-field">
                        <span>Carrier (Shipping Provider)</span>
                        <select [(ngModel)]="record.ShippingProviderID" [disabled]="!EditMode" data-testid="spa-provider-select">
                            <option value="">Select carrier...</option>
                            @for (p of Providers; track p.ID) {
                                <option [value]="p.ID">{{ p.Name }} ({{ p.Code }})</option>
                            }
                        </select>
                    </label>

                    <label class="mjo-spa-field">
                        <span>MJ Credential ID (pointer only)</span>
                        <input
                            type="text"
                            [(ngModel)]="record.CredentialID"
                            [disabled]="!EditMode || SelectedProviderRequiresNoCredential"
                            placeholder="UUID from MJ: Credentials"
                            data-testid="spa-credential-input" />
                    </label>

                    <label class="mjo-spa-field">
                        <span>Carrier Account Number</span>
                        <input type="text" [(ngModel)]="record.CarrierAccountNumber" [disabled]="!EditMode" />
                    </label>

                    <label class="mjo-spa-field">
                        <span>Status</span>
                        <select [(ngModel)]="record.Status" [disabled]="!EditMode" data-testid="spa-status-select">
                            <option value="Pending">Pending</option>
                            <option value="Active">Active</option>
                            <option value="Inactive">Inactive</option>
                        </select>
                    </label>

                    <label class="mjo-spa-field">
                        <span>Priority (lower wins)</span>
                        <input type="number" [(ngModel)]="record.Priority" [disabled]="!EditMode" />
                    </label>

                    <label class="mjo-spa-field">
                        <span>Label Format</span>
                        <select [(ngModel)]="record.LabelFormat" [disabled]="!EditMode">
                            <option value="PDF">PDF</option>
                            <option value="PNG">PNG</option>
                            <option value="ZPL">ZPL (Thermal)</option>
                        </select>
                    </label>

                    <label class="mjo-spa-field">
                        <span>Weekly Label Limit</span>
                        <input type="number" min="0" [(ngModel)]="record.WeeklyLabelLimit" [disabled]="!EditMode" placeholder="Unlimited" />
                    </label>

                    <label class="mjo-spa-field">
                        <span>Default Service Level</span>
                        <input type="text" [(ngModel)]="record.DefaultServiceLevel" [disabled]="!EditMode" placeholder="e.g. FEDEX_GROUND" />
                    </label>

                    <label class="mjo-spa-check">
                        <input type="checkbox" [(ngModel)]="record.IsLiveMode" [disabled]="!EditMode" data-testid="spa-live-checkbox" />
                        <span>Live Mode (must match Credential environment)</span>
                    </label>

                    <label class="mjo-spa-check">
                        <input type="checkbox" [(ngModel)]="record.IsDefault" [disabled]="!EditMode" data-testid="spa-default-checkbox" />
                        <span>Default company shipping account</span>
                    </label>
                </div>

                <label class="mjo-spa-field mjo-spa-field--full">
                    <span>Non-Secret Config JSON</span>
                    <textarea rows="4" [(ngModel)]="record.ConfigJSON" [disabled]="!EditMode" data-testid="spa-config-json"></textarea>
                </label>

                <label class="mjo-spa-field mjo-spa-field--full">
                    <span>Comments</span>
                    <textarea rows="2" [(ngModel)]="record.Comments" [disabled]="!EditMode"></textarea>
                </label>
            </div>
        }
    `,
    styles: [
        `
            .mjo-spa-form {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                padding: var(--mj-space-4, 16px);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
            .mjo-spa-header {
                display: flex;
                justify-content: space-between;
                align-items: flex-start;
                border-bottom: 1px solid var(--mj-border-subtle);
                padding-bottom: var(--mj-space-3, 12px);
            }
            .mjo-spa-title {
                margin: 0;
                font-size: var(--mj-text-lg, 18px);
                color: var(--mj-text-primary);
            }
            .mjo-spa-sub {
                margin: 4px 0 0;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
            }
            .mjo-spa-badge {
                padding: 4px 10px;
                border-radius: var(--mj-radius-full, 999px);
                font-size: var(--mj-text-xs, 12px);
                font-weight: 600;
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-primary);
            }
            .mjo-spa-badge[data-status='Active'] {
                color: var(--mj-status-success);
            }
            .mjo-spa-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
                gap: var(--mj-space-3, 12px);
            }
            .mjo-spa-field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
            }
            .mjo-spa-field input,
            .mjo-spa-field select,
            .mjo-spa-field textarea {
                padding: 7px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                border: 1px solid var(--mj-border-default);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
            .mjo-spa-check {
                display: flex;
                align-items: center;
                gap: 8px;
                font-size: var(--mj-text-sm, 13px);
                color: var(--mj-text-primary);
                padding-top: 16px;
            }
            .mjo-spa-field--full {
                width: 100%;
            }
        `,
    ],
})
export class BizAppsShippingProviderAccountFormComponent extends BaseFormComponent implements OnInit {
    public declare record: mjBizAppsOrdersShippingProviderAccountEntity;
    public Providers: mjBizAppsOrdersShippingProviderEntity[] = [];

    public get SelectedProviderRequiresNoCredential(): boolean {
        const provider = this.Providers.find((p) => p.ID === this.record?.ShippingProviderID);
        return Boolean(provider && !provider.CredentialTypeID);
    }

    public override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        await LoadOrdersEngine(Metadata.Provider, Metadata.Provider.CurrentUser);
        this.Providers = [...OrdersEngine.Instance.ShippingProviders].sort((a, b) => a.Sequence - b.Sequence);
        this.cdr.markForCheck();
    }
}

export function LoadShippingProviderAccountFormComponent(): void {
    // tree-shaking anchor
}
