/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Standing Orders` (F-13 & F-29):
 *   - Wrapped in `<mj-record-form-container>` for standard MJ Explorer toolbar & persistence
 *   - Full-width ERP header card with KPI counters (Active Series / Fulfilled / Held) and Dry-Run Preview CTA
 *   - True Read Mode vs. Edit Mode separation (clean formatted values & pills in Read Mode; styled controls in Edit Mode)
 *   - Styled segmented Payment Mode selector (`Free` | `SavedCard` | `InvoiceTerms`) with zero native browser radio circles
 *   - Clean tabbed layout (`Overview | Tracked Series | Holds & Review | Fulfillment History`) with live badge counts
 *   - Polished Tracked Series override editor drawer and high-craft Holds & Review action cards
 *   - Zero data-access service layer; uses `record.ProviderToUse` (multi-provider safe) and `--mj-*` tokens exclusively
 */
import { ChangeDetectionStrategy, Component, OnInit, inject } from '@angular/core';
import { BaseFormComponent, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import { CompositeKey, Metadata, RunView, type IMetadataProvider } from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { NavigationService } from '@memberjunction/ng-shared';
import type { TabConfig } from '@memberjunction/ng-ui-components';
import {
    GIFT_CARD_SIGNATURE_MAX_LENGTH,
    GIFT_MESSAGE_MAX_LENGTH,
    LoadOrdersEngine,
    NormalizeGiftText,
    OrdersEngine,
    OrdersResolveStandingOrderHoldOperation,
    OrdersRunStandingOrdersOperation,
    RequireUUID,
    ResolveEffectiveGiftNote,
    type EffectiveGiftNote,
    type OrdersRunStandingOrdersOutput,
    type mjBizAppsOrdersPaymentTermsTypeEntity,
    type mjBizAppsOrdersProductEntity,
    type mjBizAppsOrdersStandingOrderEntity,
    type mjBizAppsOrdersStandingOrderFulfillmentEntity,
    type mjBizAppsOrdersStandingOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_COMMON_ENTITIES, MJO_ENTITIES } from '../../data/entity-names';
import { FormatDate, FormatMoney } from '../../panels/money-format';
import { DispatchFormNavigation } from '../form-navigation-helper';

export type StandingOrderFormPaymentMode = 'Free' | 'SavedCard' | 'InvoiceTerms';
export type StandingOrderFormTab = 'overview' | 'series' | 'holds' | 'history';

/** Human-readable label for a Standing Order payment mode. */
export function HumanizeStandingOrderPaymentMode(
    mode: StandingOrderFormPaymentMode | string | null | undefined,
    termsName?: string | null,
): string {
    switch (mode) {
        case 'Free':
            return 'Free Order (100% Giveaway)';
        case 'SavedCard':
            return 'Saved Card / ACH';
        case 'InvoiceTerms':
            return termsName?.trim() ? `Invoice Terms (${termsName.trim()})` : 'Invoice Terms (Net 30)';
        default:
            return mode?.trim() || 'Not configured';
    }
}

/** Human-readable label for `StandingOrder.PauseSource` / `StandingOrderLine.PauseSource`. */
export function HumanizeStandingOrderPauseSource(source: string | null | undefined): string {
    switch (source) {
        case 'PaymentFailure':
            return 'Payment Failure';
        case 'CRMSignal':
            return 'CRM Signal';
        case 'Customer':
            return 'Customer Request';
        case 'Manual':
            return 'Manual';
        default:
            return source?.trim() || 'Manual';
    }
}

/** Human-readable label for `StandingOrderFulfillment.HoldReason`. */
export function HumanizeStandingOrderHoldReason(reason: string | null | undefined): string {
    switch (reason) {
        case 'PaymentDeclined':
            return 'Payment Declined';
        case 'PriceCapExceeded':
            return 'Price Cap Exceeded';
        case 'AuthenticationRequired':
            return 'Authentication Required';
        case 'PaymentOutcomeUnknown':
            return 'Payment Outcome Unknown';
        case 'NoShipToAddress':
            return 'No Ship-To Address';
        case 'CardInactive':
            return 'Saved Card Inactive';
        case 'OrderConfirmFailed':
            return 'Order Confirmation Failed';
        default:
            return reason?.trim() || 'Hold Pending Review';
    }
}

/** Human-readable label for `StandingOrderFulfillment.SkipReason`. */
export function HumanizeStandingOrderSkipReason(reason: string | null | undefined): string {
    switch (reason) {
        case 'SupersededByNewerEdition':
            return 'Superseded by Newer Edition';
        case 'MaxEditionsReached':
            return 'Max Editions Reached';
        case 'ManualSkip':
            return 'Manually Skipped';
        default:
            return reason?.trim() || 'Skipped';
    }
}

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Standing Orders', 2)
@Component({
    standalone: false,
    selector: 'bizapps-standing-order-form',
    changeDetection: ChangeDetectionStrategy.OnPush,
    templateUrl: './standing-order-form.component.html',
    styleUrls: ['./standing-order-form.component.css'],
})
export class BizAppsStandingOrderFormComponent extends BaseFormComponent implements OnInit {
    public declare record: mjBizAppsOrdersStandingOrderEntity;
    public ActiveTab: StandingOrderFormTab = 'overview';
    public PaymentTermsTypes: mjBizAppsOrdersPaymentTermsTypeEntity[] = [];
    public Products: mjBizAppsOrdersProductEntity[] = [];
    public Lines: mjBizAppsOrdersStandingOrderLineEntity[] = [];
    public HeldFulfillments: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
    public FulfillmentHistory: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
    public RunningPreview = false;
    public PreviewOutput: OrdersRunStandingOrdersOutput | null = null;
    public PreviewError: string | null = null;
    public ResolvingHold = false;
    public HoldStatusMessage: string | null = null;
    public AddingLine = false;
    public LineError: string | null = null;

    public NewLineProductID = '';
    public NewLineQuantity = 1;
    public NewLineMaxUnitPrice: number | null = null;
    public NewLineMaxEditions: number | null = null;
    public EditingLineID: string | null = null;
    public SavingLine = false;
    public readonly GiftMessageMaxLength = GIFT_MESSAGE_MAX_LENGTH;
    public readonly GiftCardSignatureMaxLength = GIFT_CARD_SIGNATURE_MAX_LENGTH;
    public CustomerPaymentMethods: Array<{ ID: string; DisplayLabel: string | null }> = [];
    public RetryPaymentMethodID = '';
    /** F-2 (Cycle 4): Per-hold operator confirmation that no gateway charge exists before Skip/Cancel on PaymentOutcomeUnknown. */
    public ConfirmNoChargeByHoldID: Record<string, boolean> = {};
    public ConfirmNoChargeNoteByHoldID: Record<string, string> = {};

    protected navigationService = inject(NavigationService, { optional: true });

    /** F-13: Track selected payment mode explicitly so choosing InvoiceTerms renders the terms picker even before a terms ID is chosen. */
    private selectedPaymentMode: StandingOrderFormPaymentMode | null = null;

    public override OnFormNavigate(event: FormNavigationEvent): void {
        this.Navigate.emit(event);
        DispatchFormNavigation(event, this.navigationService);
    }

    private get activeProvider(): IMetadataProvider {
        return this.ProviderToUse ?? Metadata.Provider;
    }

    public get ActivePaymentMode(): StandingOrderFormPaymentMode {
        if (this.selectedPaymentMode) return this.selectedPaymentMode;
        if (this.record?.IsFreeOrder) return 'Free';
        if (this.record?.PaymentTermsTypeID) return 'InvoiceTerms';
        return 'SavedCard';
    }

    public get PaymentTermsDisplayName(): string | null {
        if (!this.record) return null;
        if (this.record.PaymentTermsType?.trim()) return this.record.PaymentTermsType.trim();
        if (this.record.PaymentTermsTypeID) {
            const match = this.PaymentTermsTypes.find((t) => UUIDsEqual(t.ID, this.record.PaymentTermsTypeID));
            if (match?.Name) return match.Name;
        }
        return null;
    }

    public get SavedCardDisplayName(): string {
        if (!this.record) return 'Not selected';
        if (this.record.CustomerPaymentMethod?.trim()) return this.record.CustomerPaymentMethod.trim();
        if (this.record.CustomerPaymentMethodID) {
            const match = this.CustomerPaymentMethods.find((pm) => UUIDsEqual(pm.ID, this.record.CustomerPaymentMethodID));
            if (match?.DisplayLabel) return match.DisplayLabel;
        }
        return 'Not selected';
    }

    public get HeaderPaymentModeLabel(): string {
        return HumanizeStandingOrderPaymentMode(this.ActivePaymentMode, this.PaymentTermsDisplayName);
    }

    public get HeaderSubtitle(): string {
        const bits = [
            this.record?.BillToOrganization || this.record?.BillToPerson || null,
            this.record?.Company || null,
        ].filter((v): v is string => !!v?.trim());
        return bits.length > 0 ? bits.join(' · ') : 'Automatic edition fulfillment';
    }

    public get ActiveSeriesCount(): number {
        const headerStatus = this.record?.Status ?? 'Active';
        return this.Lines.filter((line) => (line.Status ?? headerStatus) === 'Active').length;
    }

    public get FulfilledCount(): number {
        return this.FulfillmentHistory.filter((f) => f.Status === 'Ordered').length;
    }

    public get SkippedCount(): number {
        return this.FulfillmentHistory.filter((f) => f.Status === 'Skipped').length;
    }

    public get StandingOrderTabs(): TabConfig[] {
        return [
            {
                key: 'overview',
                label: 'Overview',
                icon: 'fa-solid fa-sliders',
            },
            {
                key: 'series',
                label: 'Tracked Series',
                icon: 'fa-solid fa-layer-group',
                badge: this.Lines.length > 0 ? this.Lines.length : null,
            },
            {
                key: 'holds',
                label: 'Holds & Review',
                icon: 'fa-solid fa-triangle-exclamation',
                badge: this.HeldFulfillments.length > 0 ? this.HeldFulfillments.length : null,
                badgeVariant: this.HeldFulfillments.length > 0 ? 'warning' : 'default',
            },
            {
                key: 'history',
                label: 'Fulfillment History',
                icon: 'fa-solid fa-clock-rotate-left',
                badge: this.FulfillmentHistory.length > 0 ? this.FulfillmentHistory.length : null,
            },
        ];
    }

    public SelectTab(key: string): void {
        if (key === 'overview' || key === 'series' || key === 'holds' || key === 'history') {
            this.ActiveTab = key;
            this.cdr.markForCheck();
        }
    }

    public ClearPreview(): void {
        this.PreviewOutput = null;
        this.PreviewError = null;
        this.cdr.markForCheck();
    }

    public HumanizePaymentMode(mode: StandingOrderFormPaymentMode | string | null | undefined): string {
        const terms = mode === 'InvoiceTerms' ? this.PaymentTermsDisplayName : null;
        return HumanizeStandingOrderPaymentMode(mode, terms);
    }

    public HumanizePauseSource(source: string | null | undefined): string {
        return HumanizeStandingOrderPauseSource(source);
    }

    public HumanizeHoldReason(reason: string | null | undefined): string {
        return HumanizeStandingOrderHoldReason(reason);
    }

    public HumanizeSkipReason(reason: string | null | undefined): string {
        return HumanizeStandingOrderSkipReason(reason);
    }

    public FormatDisplayDate(val: Date | string | null | undefined, fallback = '—'): string {
        if (!val) return fallback;
        const formatted = FormatDate(val);
        return formatted === '—' ? fallback : formatted;
    }

    public OpenLinkedRecord(entityName: string, id: string | null | undefined, event?: Event): void {
        event?.preventDefault();
        event?.stopPropagation();
        if (!id) return;
        this.OnFormNavigate({
            Kind: 'record',
            EntityName: entityName,
            PrimaryKey: CompositeKey.FromID(id),
        });
    }

    public OpenCompany(event?: Event): void {
        this.OpenLinkedRecord('MJ: Companies', this.record?.CompanyID, event);
    }

    public OpenBillToOrganization(event?: Event): void {
        this.OpenLinkedRecord(MJO_COMMON_ENTITIES.Organization, this.record?.BillToOrganizationID, event);
    }

    public OpenBillToPerson(event?: Event): void {
        this.OpenLinkedRecord(MJO_COMMON_ENTITIES.Person, this.record?.BillToPersonID, event);
    }

    public OpenShipToAddress(event?: Event): void {
        this.OpenLinkedRecord(MJO_COMMON_ENTITIES.Address, this.record?.ShipToAddressID, event);
    }

    public OpenSavedPaymentMethod(event?: Event): void {
        this.OpenLinkedRecord(MJO_ENTITIES.CustomerPaymentMethod, this.record?.CustomerPaymentMethodID, event);
    }

    public OpenOrderHeader(orderHeaderID: string | null | undefined, event?: Event): void {
        this.OpenLinkedRecord(MJO_ENTITIES.OrderHeader, orderHeaderID, event);
    }

    public OpenProduct(productID: string | null | undefined, event?: Event): void {
        this.OpenLinkedRecord(MJO_ENTITIES.Product, productID, event);
    }

    public SetPaymentMode(mode: StandingOrderFormPaymentMode): void {
        if (!this.record || !this.EditMode) return;
        this.selectedPaymentMode = mode;
        if (mode === 'Free') {
            this.record.IsFreeOrder = true;
            this.record.CustomerPaymentMethodID = null;
            this.record.PaymentTermsTypeID = null;
        } else if (mode === 'SavedCard') {
            this.record.IsFreeOrder = false;
            this.record.FreeOrderReason = null;
            this.record.PaymentTermsTypeID = null;
        } else {
            this.record.IsFreeOrder = false;
            this.record.FreeOrderReason = null;
            this.record.CustomerPaymentMethodID = null;
        }
        this.cdr.markForCheck();
    }

    public OnStatusChange(status: mjBizAppsOrdersStandingOrderEntity['Status']): void {
        if (!this.record) return;
        if (status === 'Paused') {
            if (!this.record.PausedAt) this.record.PausedAt = new Date();
            if (!this.record.PauseSource) this.record.PauseSource = 'Manual';
        }
        this.cdr.markForCheck();
    }

    public override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        this.Config = { ...(this.Config ?? {}), ShowRelatedEntities: false };
        const provider = this.activeProvider;
        await LoadOrdersEngine(provider, provider.CurrentUser);
        this.PaymentTermsTypes = [...OrdersEngine.Instance.PaymentTermsTypes];
        this.Products = [...OrdersEngine.Instance.Products].filter((p) => p.Status === 'Active');
        await this.loadLinesAndHolds();
    }

    public async AddLine(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID || !this.NewLineProductID) return;
        this.AddingLine = true;
        this.LineError = null;
        this.cdr.markForCheck();
        try {
            const provider = this.activeProvider;
            const line = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderLineEntity>(
                MJO_ENTITIES.StandingOrderLine,
                provider.CurrentUser,
            );
            line.NewRecord();
            line.StandingOrderID = this.record.ID;
            line.LineNumber = this.Lines.reduce((m, l) => Math.max(m, Number(l.LineNumber ?? 0)), 0) + 1;
            line.TrackedProductID = this.NewLineProductID;
            line.Quantity = Math.max(1, Number(this.NewLineQuantity ?? 1));
            line.MaxUnitPrice = this.NewLineMaxUnitPrice != null ? Number(this.NewLineMaxUnitPrice) : null;
            line.MaxEditions = this.NewLineMaxEditions != null ? Number(this.NewLineMaxEditions) : null;
            if (!(await line.Save())) {
                throw new Error(line.LatestResult?.CompleteMessage || 'Could not add standing order line.');
            }
            this.NewLineProductID = '';
            this.NewLineQuantity = 1;
            this.NewLineMaxUnitPrice = null;
            this.NewLineMaxEditions = null;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.LineError = err instanceof Error ? err.message : 'Could not add standing order line.';
        } finally {
            this.AddingLine = false;
            this.cdr.markForCheck();
        }
    }

    private async loadLinesAndHolds(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID) return;
        const provider = this.activeProvider;
        const soID = RequireUUID(this.record.ID, 'StandingOrderID');
        const rv = RunView.FromMetadataProvider(provider);

        // F-11: Batch independent StandingOrderLine and CustomerPaymentMethod reads into ONE RunViews call (Rule 3)!
        const ownerClauses: string[] = [];
        if (this.record.BillToPersonID) {
            ownerClauses.push(`OwnerPersonID = '${RequireUUID(this.record.BillToPersonID, 'BillToPersonID')}'`);
        }
        if (this.record.BillToOrganizationID) {
            ownerClauses.push(`OwnerOrganizationID = '${RequireUUID(this.record.BillToOrganizationID, 'BillToOrganizationID')}'`);
        }
        const batchQueries: Array<{
            EntityName: string;
            ExtraFilter: string;
            OrderBy: string;
            Fields?: string[];
            ResultType: 'entity_object' | 'simple';
        }> = [
            {
                EntityName: MJO_ENTITIES.StandingOrderLine,
                ExtraFilter: `StandingOrderID = '${soID}'`,
                OrderBy: 'LineNumber ASC',
                ResultType: 'entity_object',
            },
        ];
        if (ownerClauses.length > 0) {
            batchQueries.push({
                EntityName: MJO_ENTITIES.CustomerPaymentMethod,
                ExtraFilter: `IsActive = 1 AND (${ownerClauses.join(' OR ')})`,
                Fields: ['ID', 'Nickname', 'PaymentDetail'],
                OrderBy: 'IsDefault DESC, Nickname ASC',
                ResultType: 'simple',
            });
        }

        const batchResults = await rv.RunViews(batchQueries, provider.CurrentUser);
        const linesRes = batchResults?.[0];
        this.Lines = linesRes?.Success
            ? ((linesRes.Results as mjBizAppsOrdersStandingOrderLineEntity[] | undefined) ?? [])
            : [];

        if (ownerClauses.length > 0) {
            const pmRes = batchResults?.[1];
            if (pmRes?.Success) {
                const pmRows =
                    (pmRes.Results as Array<{ ID: string; Nickname?: string | null; PaymentDetail?: string | null }> | undefined) ?? [];
                this.CustomerPaymentMethods = pmRows.map((r) => ({
                    ID: r.ID,
                    DisplayLabel: r.Nickname || r.PaymentDetail || r.ID,
                }));
            } else {
                this.CustomerPaymentMethods = [];
                this.HoldStatusMessage = `Could not load saved payment methods: ${pmRes?.ErrorMessage || 'query failed'}`;
            }
        } else {
            this.CustomerPaymentMethods = [];
        }

        if (this.Lines.length > 0) {
            const lineIDs = this.Lines.map((l) => `'${RequireUUID(l.ID, 'StandingOrderLineID')}'`).join(',');
            const fulfRes = await rv.RunView<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                {
                    EntityName: MJO_ENTITIES.StandingOrderFulfillment,
                    ExtraFilter: `StandingOrderLineID IN (${lineIDs})`,
                    OrderBy: 'ProcessedAt DESC',
                    ResultType: 'entity_object',
                },
                provider.CurrentUser,
            );
            const allFulfillments = fulfRes.Success ? fulfRes.Results ?? [] : [];
            this.FulfillmentHistory = allFulfillments;
            this.HeldFulfillments = allFulfillments.filter((f) => f.Status === 'Held');
        } else {
            this.FulfillmentHistory = [];
            this.HeldFulfillments = [];
        }
        this.cdr.markForCheck();
    }

    public async RunDryRunPreview(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID || this.RunningPreview) return;
        this.RunningPreview = true;
        this.PreviewError = null;
        this.cdr.markForCheck();
        try {
            const op = new OrdersRunStandingOrdersOperation();
            const res = await op.Execute({
                StandingOrderIDs: [this.record.ID],
                Preview: true,
            });
            if (!res.Success || !res.Output) {
                throw new Error(res.ErrorMessage || 'Dry-run preview failed.');
            }
            this.PreviewOutput = res.Output;
        } catch (err) {
            this.PreviewError = err instanceof Error ? err.message : 'Dry-run preview failed.';
        } finally {
            this.RunningPreview = false;
            this.cdr.markForCheck();
        }
    }

    public LineLabelByID(lineID: string | null | undefined): string {
        if (!lineID) return 'Standing Order Group';
        const match = this.Lines.find((l) => l.ID.toLowerCase() === lineID.toLowerCase());
        if (!match) return 'Standing Order Line';
        const prod = match.TrackedProduct || this.ProductNameByID(match.TrackedProductID);
        return `Line #${match.LineNumber} · ${prod}`;
    }

    public ProductNameByID(productID: string | null | undefined): string {
        if (!productID) return '—';
        const match = this.Products.find((p) => p.ID.toLowerCase() === productID.toLowerCase());
        return match?.Name ?? OrdersEngine.Instance.ProductByID(productID)?.Name ?? productID;
    }

    public FormatMoney(amount: number | null | undefined): string {
        return amount != null ? FormatMoney(Number(amount)) : '—';
    }

    public IsCardHold(holdReason: string | null | undefined): boolean {
        return (
            holdReason === 'PaymentDeclined' ||
            holdReason === 'CardInactive' ||
            holdReason === 'AuthenticationRequired' ||
            holdReason === 'PaymentOutcomeUnknown'
        );
    }

    public EffectiveLineStatus(line: mjBizAppsOrdersStandingOrderLineEntity): 'Active' | 'Paused' | 'Ended' {
        return line.Status ?? this.record?.Status ?? 'Active';
    }

    public EffectiveGiftNoteForLine(line: mjBizAppsOrdersStandingOrderLineEntity): EffectiveGiftNote {
        return ResolveEffectiveGiftNote(line, this.record);
    }

    public HasLineGiftOverride(line: mjBizAppsOrdersStandingOrderLineEntity): boolean {
        return NormalizeGiftText(line.GiftMessage) !== null || NormalizeGiftText(line.GiftCardSignature) !== null;
    }

    public SetHeaderGiftField(field: 'GiftMessage' | 'GiftCardSignature', value: string): void {
        if (!this.record) return;
        this.record[field] = NormalizeGiftText(value);
        this.cdr.markForCheck();
    }

    public SetLineGiftField(
        line: mjBizAppsOrdersStandingOrderLineEntity,
        field: 'GiftMessage' | 'GiftCardSignature',
        value: string,
    ): void {
        line[field] = NormalizeGiftText(value);
        this.cdr.markForCheck();
    }

    public get LineGiftMessagePlaceholder(): string {
        const inherited = NormalizeGiftText(this.record?.GiftMessage);
        return inherited ? `Inherits header: "${inherited}"` : 'Inherit standing order default';
    }

    public get LineGiftSignaturePlaceholder(): string {
        const inherited = NormalizeGiftText(this.record?.GiftCardSignature);
        return inherited ? `Inherits header: ${inherited}` : 'Inherit standing order default';
    }

    public FormatDateInput(val: Date | string | null | undefined): string {
        if (!val) return '';
        const d = val instanceof Date ? val : new Date(val);
        return Number.isNaN(d.getTime()) ? '' : d.toISOString().slice(0, 10);
    }

    public SetLineDate(
        line: mjBizAppsOrdersStandingOrderLineEntity,
        field: 'StartDate' | 'EndDate',
        iso: string,
    ): void {
        const trimmed = (iso ?? '').trim();
        line[field] = trimmed ? new Date(`${trimmed}T00:00:00.000Z`) : null;
    }

    private revertEditingLine(): void {
        if (!this.EditingLineID) return;
        const openLine = this.Lines.find((l) => l.ID === this.EditingLineID);
        if (openLine && typeof openLine.Revert === 'function') {
            openLine.Revert();
        }
    }

    public StartEditLine(line: mjBizAppsOrdersStandingOrderLineEntity): void {
        // F-8: Revert any previously open edited line before switching rows
        if (this.EditingLineID && this.EditingLineID !== line.ID) {
            this.revertEditingLine();
        }
        this.EditingLineID = line.ID;
        this.LineError = null;
        this.cdr.markForCheck();
    }

    public CancelEditLine(): void {
        // F-8: Undo unsaved inline edits on Cancel so stale values never remain in the table!
        this.revertEditingLine();
        this.EditingLineID = null;
        this.LineError = null;
        this.cdr.markForCheck();
    }

    public async SaveLine(line: mjBizAppsOrdersStandingOrderLineEntity): Promise<void> {
        if (line.Status === 'Paused' && !(line.PauseReason ?? '').trim()) {
            this.LineError = 'A PauseReason is required when pausing a standing order line.';
            this.cdr.markForCheck();
            return;
        }
        this.SavingLine = true;
        this.LineError = null;
        this.cdr.markForCheck();
        try {
            line.GiftMessage = NormalizeGiftText(line.GiftMessage);
            line.GiftCardSignature = NormalizeGiftText(line.GiftCardSignature);
            if (!(await line.Save())) {
                throw new Error(line.LatestResult?.CompleteMessage || 'Could not save standing order line.');
            }
            this.EditingLineID = null;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.LineError = err instanceof Error ? err.message : 'Could not save standing order line.';
        } finally {
            this.SavingLine = false;
            this.cdr.markForCheck();
        }
    }

    public async ResolveHold(fulfillmentID: string, action: 'Retry' | 'Skip' | 'Cancel'): Promise<void> {
        const hold = (this.HeldFulfillments ?? []).find((h) => h.ID === fulfillmentID);
        const isUnknownOutcome = hold?.HoldReason === 'PaymentOutcomeUnknown';
        const confirmChecked = Boolean(this.ConfirmNoChargeByHoldID?.[fulfillmentID]);
        if ((action === 'Skip' || action === 'Cancel') && isUnknownOutcome && !confirmChecked) {
            this.HoldStatusMessage =
                'Verify the payment gateway and check "Confirmed no gateway charge exists" before skipping or cancelling a Payment Outcome Unknown hold.';
            this.cdr.markForCheck();
            return;
        }
        this.ResolvingHold = true;
        this.HoldStatusMessage = null;
        this.cdr.markForCheck();
        try {
            const op = new OrdersResolveStandingOrderHoldOperation();
            const confirmNote = (this.ConfirmNoChargeNoteByHoldID?.[fulfillmentID] ?? '').trim() || undefined;
            const res = await op.Execute({
                StandingOrderFulfillmentIDs: [fulfillmentID],
                Action: action,
                NewCustomerPaymentMethodID:
                    action === 'Retry' && this.RetryPaymentMethodID.trim() ? this.RetryPaymentMethodID.trim() : undefined,
                ...(isUnknownOutcome && confirmChecked
                    ? {
                          ConfirmNoExistingCharge: true,
                          OperatorConfirmationNote: confirmNote,
                      }
                    : {}),
            });
            if (!res.Success || !res.Output?.Success) {
                throw new Error(res.ErrorMessage || res.Output?.Failures?.[0]?.Error || 'Hold resolution failed.');
            }
            this.RetryPaymentMethodID = '';
            if (this.ConfirmNoChargeByHoldID) delete this.ConfirmNoChargeByHoldID[fulfillmentID];
            if (this.ConfirmNoChargeNoteByHoldID) delete this.ConfirmNoChargeNoteByHoldID[fulfillmentID];
            this.HoldStatusMessage = `Hold resolved (${action}).`;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.HoldStatusMessage = err instanceof Error ? err.message : 'Could not resolve hold.';
        } finally {
            this.ResolvingHold = false;
            this.cdr.markForCheck();
        }
    }
}

export function LoadStandingOrderFormComponent(): void {
    void BizAppsStandingOrderFormComponent;
}
