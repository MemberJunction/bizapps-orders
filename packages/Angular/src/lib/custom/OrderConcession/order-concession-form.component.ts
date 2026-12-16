import { Component, DoCheck } from '@angular/core';
import { RunView } from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {
    FormatOrderLineOption,
    OrdersEngine,
    RequireUUID,
    type mjBizAppsOrdersOrderConcessionEntity,
} from '@mj-biz-apps/orders-entities';
import { mjBizAppsOrdersOrderConcessionFormComponent } from '../../generated/Entities/mjBizAppsOrdersOrderConcession/mjbizappsordersorderconcession.form.component';

const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';

export interface ConcessionOrderLineOption {
    ID: string;
    LineNumber: number;
    Label: string;
}

interface OrderLineLookupRow {
    ID: string;
    LineNumber: number;
    ProductID: string | null;
    Product?: string | null;
    Quantity: number;
    UnitPrice: number;
    LineTotalNet: number | null;
}

/**
 * Custom Order Concession form (golive #511 item 5).
 *
 * Replaces the raw GUID `OrderLineID` textbox with a human-readable dropdown limited to the chosen
 * order's lines ("Line 2 — Skip Analyst — $90,000.00").
 */
@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Concessions', 10)
@Component({
    standalone: false,
    selector: 'bizapps-order-concession-form',
    templateUrl: './order-concession-form.component.html',
    styleUrls: ['./order-concession-form.component.css'],
})
export class BizAppsOrderConcessionFormComponent extends mjBizAppsOrdersOrderConcessionFormComponent implements DoCheck {
    public declare record: mjBizAppsOrdersOrderConcessionEntity;

    public LineOptions: ConcessionOrderLineOption[] = [];
    public LoadingLines = false;
    public LinesError: string | null = null;

    private lastOrderHeaderID: string | null = null;
    private loadSeq = 0;

    override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        await this.syncOrderLines();
    }

    public ngDoCheck(): void {
        const current = this.record?.OrderHeaderID ?? null;
        if (current !== this.lastOrderHeaderID) {
            void this.syncOrderLines();
        }
    }

    public get SelectedLineLabel(): string {
        const id = this.record?.OrderLineID;
        if (!id) return '—';
        const match = this.LineOptions.find((o) => UUIDsEqual(o.ID, id));
        return match ? match.Label : id;
    }

    public IsLineSelected(optionID: string): boolean {
        return !!this.record?.OrderLineID && UUIDsEqual(this.record.OrderLineID, optionID);
    }

    public OnLinePicked(value: string): void {
        if (!this.record || !this.EditMode) return;
        this.record.OrderLineID = value ? value : null;
        this.cdr.markForCheck();
    }

    public OpenSelectedLine(): void {
        const id = this.record?.OrderLineID;
        if (!id) return;
        this.OnFormNavigate({
            Kind: 'record',
            EntityName: ORDER_LINE_ENTITY,
            PrimaryKey: { KeyValuePairs: [{ FieldName: 'ID', Value: id }] } as never,
        });
    }

    private async syncOrderLines(): Promise<void> {
        const orderID = this.record?.OrderHeaderID ?? null;
        this.lastOrderHeaderID = orderID;
        const seq = ++this.loadSeq;
        this.LinesError = null;
        if (!orderID) {
            this.LineOptions = [];
            this.LoadingLines = false;
            this.cdr.markForCheck();
            return;
        }
        this.LoadingLines = true;
        this.cdr.markForCheck();
        try {
            await OrdersEngine.Instance.EnsureLoaded().catch(() => undefined);
            const rv = new RunView();
            const res = await rv.RunView<OrderLineLookupRow>({
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${RequireUUID(orderID, 'OrderHeaderID')}'`,
                OrderBy: 'LineNumber ASC',
                Fields: ['ID', 'LineNumber', 'ProductID', 'Product', 'Quantity', 'UnitPrice', 'LineTotalNet'],
                ResultType: 'simple',
                BypassCache: true,
            });
            if (seq !== this.loadSeq) return;
            if (!res?.Success) {
                this.LinesError = res?.ErrorMessage || 'Could not load lines for this order.';
                this.LineOptions = [];
                return;
            }
            this.LineOptions = (res.Results ?? []).map((row) => {
                const productName =
                    row.Product?.trim() ||
                    (row.ProductID ? OrdersEngine.Instance.ProductByID(row.ProductID)?.Name : null) ||
                    null;
                return {
                    ID: row.ID,
                    LineNumber: Number(row.LineNumber ?? 0),
                    Label: FormatOrderLineOption({
                        LineNumber: row.LineNumber,
                        ProductName: productName,
                        Quantity: row.Quantity,
                        UnitPrice: row.UnitPrice,
                        LineTotalNet: row.LineTotalNet,
                    }),
                };
            });
            // If the user switched to a different order and the current OrderLineID doesn't belong to it, clear it.
            if (
                this.EditMode &&
                this.record?.OrderLineID &&
                !this.LineOptions.some((o) => UUIDsEqual(o.ID, this.record.OrderLineID))
            ) {
                this.record.OrderLineID = null;
            }
        } catch (err) {
            if (seq !== this.loadSeq) return;
            this.LinesError = err instanceof Error ? err.message : 'Could not load lines for this order.';
            this.LineOptions = [];
        } finally {
            if (seq === this.loadSeq) {
                this.LoadingLines = false;
                this.cdr.markForCheck();
            }
        }
    }
}

/** Tree-shaking prevention anchor function */
export function LoadOrderConcessionFormComponent(): void {
    // Anchors BizAppsOrderConcessionFormComponent in bundlers
}
