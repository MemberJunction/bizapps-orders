/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Shipping Provider Accounts`.
 *
 * - Wrapped in `<mj-record-form-container>` for full MJ Explorer toolbar/save/delete integration (F-29).
 * - Includes Company, ShipFromAddressID, CredentialID (MJ: Credentials pointer), StartsAt, and EndsAt.
 * - Uses `record.ProviderToUse` (multi-provider safe) and reads the cached carrier catalog from
 *   `OrdersEngine.Instance.ShippingProviders` (Rule 1). Zero data-access service layer; `--mj-*` tokens only.
 */
import { ChangeDetectionStrategy, Component, OnInit } from '@angular/core';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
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
            <mj-record-form-container
                [Record]="record"
                [FormComponent]="this"
                (Navigate)="OnFormNavigate($event)"
                (DeleteRequested)="OnDeleteRequested()"
                (FavoriteToggled)="OnFavoriteToggled()"
                (HistoryRequested)="OnHistoryRequested()"
                (ListManagementRequested)="OnListManagementRequested()">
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

                        <div class="mjo-spa-field">
                            <mj-form-field
                                [Record]="record"
                                [ShowLabel]="true"
                                FieldName="CompanyID"
                                Type="textbox"
                                [EditMode]="EditMode"
                                [FormContext]="formContext"
                                LinkType="Record">
                            </mj-form-field>
                        </div>

                        <label class="mjo-spa-field">
                            <span>Carrier (Shipping Provider)</span>
                            <select [(ngModel)]="record.ShippingProviderID" [disabled]="!EditMode" data-testid="spa-provider-select">
                                <option value="">Select carrier...</option>
                                @for (p of Providers; track p.ID) {
                                    <option [value]="p.ID">{{ p.Name }} ({{ p.Code }})</option>
                                }
                            </select>
                        </label>

                        <div class="mjo-spa-field">
                            <mj-form-field
                                [Record]="record"
                                [ShowLabel]="true"
                                FieldName="CredentialID"
                                Type="textbox"
                                [EditMode]="EditMode && !SelectedProviderRequiresNoCredential"
                                [FormContext]="formContext"
                                LinkType="Record">
                            </mj-form-field>
                        </div>

                        <div class="mjo-spa-field">
                            <mj-form-field
                                [Record]="record"
                                [ShowLabel]="true"
                                FieldName="ShipFromAddressID"
                                Type="textbox"
                                [EditMode]="EditMode"
                                [FormContext]="formContext"
                                LinkType="Record">
                            </mj-form-field>
                        </div>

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

                        <div class="mjo-spa-field">
                            <mj-form-field
                                [Record]="record"
                                [ShowLabel]="true"
                                FieldName="StartsAt"
                                Type="datepicker"
                                [EditMode]="EditMode"
                                [FormContext]="formContext">
                            </mj-form-field>
                        </div>

                        <div class="mjo-spa-field">
                            <mj-form-field
                                [Record]="record"
                                [ShowLabel]="true"
                                FieldName="EndsAt"
                                Type="datepicker"
                                [EditMode]="EditMode"
                                [FormContext]="formContext">
                            </mj-form-field>
                        </div>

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
                        <textarea rows="8" [(ngModel)]="record.ConfigJSON" [disabled]="!EditMode" data-testid="spa-config-json"></textarea>
                    </label>

                    <label class="mjo-spa-field mjo-spa-field--full">
                        <span>Comments</span>
                        <textarea rows="2" [(ngModel)]="record.Comments" [disabled]="!EditMode"></textarea>
                    </label>
                </div>
            </mj-record-form-container>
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
                grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
                gap: var(--mj-space-3, 12px);
            }
            .mjo-spa-field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
                min-width: 0;
            }
            /* Stack mj-form-field label above control inside multi-column cards so the default
               200px horizontal label column never squeezes FK/date inputs to a sliver. */
            .mjo-spa-field ::ng-deep .mj-forms-field {
                display: flex;
                flex-direction: column;
                align-items: stretch;
                gap: 4px;
                padding: 0;
            }
            .mjo-spa-field ::ng-deep .mj-forms-field-label {
                font-size: var(--mj-text-xs, 12px);
                font-weight: 500;
                color: var(--mj-text-secondary);
                padding-top: 0;
            }
            .mjo-spa-field ::ng-deep .mj-forms-field--editing:hover {
                margin: 0;
                padding: 0;
            }
            .mjo-spa-field ::ng-deep .mj-fk-search .mj-forms-field-input {
                padding-right: 48px;
                text-overflow: ellipsis;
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

    private get activeProvider(): IMetadataProvider {
        return this.ProviderToUse ?? Metadata.Provider;
    }

    public override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        const provider = this.activeProvider;
        await LoadOrdersEngine(provider, provider.CurrentUser);
        this.Providers = [...OrdersEngine.Instance.ShippingProviders].sort((a, b) => a.Sequence - b.Sequence);
        this.cdr.markForCheck();
    }
}

export function LoadShippingProviderAccountFormComponent(): void {
    void BizAppsShippingProviderAccountFormComponent;
}
