import { ChangeDetectorRef, Component, Directive, OnChanges, OnInit, inject } from '@angular/core';
import { BaseEntity, Metadata } from '@memberjunction/core';
import { RegisterClassEx } from '@memberjunction/global';
import { BaseFormPanel } from '@memberjunction/ng-base-forms';
import {
    LoadOrdersEngine,
    OrdersEngine,
    type mjBizAppsOrdersDimensionDefaultEntity,
    type mjBizAppsOrdersProductCategoryEntity,
    type mjBizAppsOrdersProductEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';

const COMPANY_ENTITY = 'MJ: Companies';
import {
    GetCompanyDimensionValueIDs,
    GetDimensionOptions,
    type MJODimensionOption,
} from '../data/orders-queries';
import {
    BuildDimensionDefaultRows,
    FilterDimensionValuesForCompany,
    IsMissingProductDimensionDefault,
    type InheritanceTarget,
    type ResolvedDimensionRow,
} from './product-dimensions.model';

const DIMENSIONS_PANEL_TEMPLATE = `
<mj-collapsible-panel
    SectionKey="dimensions"
    SectionName="Dimensions"
    Icon="fa-solid fa-tags"
    Variant="related-entity"
    [Form]="FormComponent"
    [FormContext]="FormContext"
    [DefaultExpanded]="true">
    @if (!Record.IsSaved) {
        <div class="mjo-dim__muted">Save this record first to assign dimension defaults.</div>
    } @else {
        @if (MissingProductDimensionWarning) {
            <div class="mjo-dim__warn" role="alert">
                <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                <span>
                    This active, sellable product has no <strong>Product</strong> dimension default.
                    Orders containing this product will be refused at confirm until one is assigned.
                </span>
            </div>
        }
        @if (ErrorMessage) {
            <div class="mjo-dim__err" role="alert">{{ ErrorMessage }}</div>
        }

        @if (Loading) {
            <div class="mjo-dim__muted">Loading dimension defaults…</div>
        } @else if (Rows.length === 0) {
            <div class="mjo-dim__muted">No dimension defaults configured or inherited yet.</div>
        } @else {
            <table class="mjo-dim__table">
                <thead>
                    <tr>
                        <th>Dimension</th>
                        <th>Value</th>
                        <th>Status</th>
                        <th>Source</th>
                        <th class="mjo-dim__actcol"></th>
                    </tr>
                </thead>
                <tbody>
                    @for (row of Rows; track row.ID + ':' + row.Source) {
                        <tr [class.is-inactive]="row.Status !== 'Active'">
                            <td>
                                <strong>{{ row.DimensionName }}</strong>
                                @if (row.DimensionCode) {
                                    <span class="mjo-dim__code">{{ row.DimensionCode }}</span>
                                }
                            </td>
                            <td>
                                @if (EditingRowID === row.ID && !row.Inherited) {
                                    <select class="mjo-dim__select" [(ngModel)]="EditValueID" [disabled]="Saving">
                                        @for (v of ValuesForDimension(row.DimensionID); track v.ID) {
                                            <option [value]="v.ID">{{ v.Code }} — {{ v.Name }}</option>
                                        }
                                    </select>
                                } @else {
                                    {{ row.DimensionValueCode ? row.DimensionValueCode + ' — ' : '' }}{{ row.DimensionValueName }}
                                }
                            </td>
                            <td>
                                <span class="mjo-dim__badge" [class.is-active]="row.Status === 'Active'">
                                    {{ row.Status }}
                                </span>
                                @if (row.EndedAt) {
                                    <span class="mjo-dim__muted"> (ended {{ row.EndedAt }})</span>
                                }
                            </td>
                            <td>
                                @if (row.Inherited) {
                                    <span class="mjo-dim__inherited">Inherited from {{ row.Source }}</span>
                                } @else {
                                    <span>Direct</span>
                                }
                            </td>
                            <td class="mjo-dim__actcol">
                                @if (!row.Inherited && row.Status === 'Active') {
                                    @if (EditingRowID === row.ID) {
                                        <button type="button" class="mjo-dim__btn mjo-dim__btn--primary" [disabled]="Saving || !EditValueID" (click)="SaveEdit(row)">Save</button>
                                        <button type="button" class="mjo-dim__btn" [disabled]="Saving" (click)="CancelEdit()">Cancel</button>
                                    } @else {
                                        <button type="button" class="mjo-dim__btn" [disabled]="Saving" (click)="StartEdit(row)">Change</button>
                                        <button type="button" class="mjo-dim__btn mjo-dim__btn--danger" [disabled]="Saving" (click)="EndDefault(row)">End</button>
                                    }
                                }
                            </td>
                        </tr>
                    }
                </tbody>
            </table>
        }

        <div class="mjo-dim__add">
            <select class="mjo-dim__select" [(ngModel)]="NewDimensionID" (ngModelChange)="OnNewDimensionChange()" [disabled]="Saving">
                <option value="">Add dimension default…</option>
                @for (d of Dimensions; track d.ID) {
                    <option [value]="d.ID">{{ d.Name }} ({{ d.Code }})</option>
                }
            </select>
            @if (NewDimensionID) {
                <select class="mjo-dim__select" [(ngModel)]="NewValueID" [disabled]="Saving">
                    <option value="">Select value…</option>
                    @for (v of ValuesForDimension(NewDimensionID); track v.ID) {
                        <option [value]="v.ID">{{ v.Code }} — {{ v.Name }}</option>
                    }
                </select>
                <button type="button" class="mjo-dim__btn mjo-dim__btn--primary" [disabled]="Saving || !NewValueID" (click)="AddDefault()">
                    Add
                </button>
                @if (HasCompanyFilter) {
                    <label class="mjo-dim__toggle">
                        <input type="checkbox" [(ngModel)]="ShowAllValues" />
                        Show all values
                    </label>
                }
            }
        </div>
    }
</mj-collapsible-panel>
`;

const DIMENSIONS_PANEL_STYLES = `
.mjo-dim__warn {
    display: flex; align-items: flex-start; gap: 8px; padding: 10px 12px; margin-bottom: 12px;
    border-radius: 6px; background: #fff7ed; border: 1px solid #fdba74; color: #9a3412; font-size: 13px;
}
.mjo-dim__err {
    padding: 8px 12px; margin-bottom: 10px; border-radius: 6px;
    background: #fef2f2; border: 1px solid #fecaca; color: #991b1b; font-size: 13px;
}
.mjo-dim__muted { color: var(--mj-text-muted, #64748b); font-size: 13px; }
.mjo-dim__table { width: 100%; border-collapse: collapse; font-size: 13px; margin-bottom: 12px; }
.mjo-dim__table th, .mjo-dim__table td { padding: 8px 10px; border-bottom: 1px solid var(--mj-border-subtle, #e2e8f0); text-align: left; }
.mjo-dim__table th { font-weight: 600; color: var(--mj-text-secondary, #475569); font-size: 12px; }
.mjo-dim__table tr.is-inactive { opacity: 0.6; }
.mjo-dim__code { margin-left: 6px; font-size: 11px; color: var(--mj-text-muted, #64748b); font-family: monospace; }
.mjo-dim__badge { display: inline-block; padding: 2px 7px; border-radius: 999px; font-size: 11px; background: #e2e8f0; color: #334155; }
.mjo-dim__badge.is-active { background: #dcfce7; color: #166534; }
.mjo-dim__inherited { font-size: 12px; color: #0369a1; background: #e0f2fe; padding: 2px 7px; border-radius: 999px; }
.mjo-dim__actcol { white-space: nowrap; text-align: right; }
.mjo-dim__add { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin-top: 8px; }
.mjo-dim__select { padding: 6px 8px; border: 1px solid var(--mj-border-default, #cbd5e1); border-radius: 5px; font-size: 13px; min-width: 180px; }
.mjo-dim__btn { padding: 5px 10px; border-radius: 5px; border: 1px solid var(--mj-border-default, #cbd5e1); background: var(--mj-bg-surface, #fff); font-size: 12px; cursor: pointer; margin-left: 4px; }
.mjo-dim__btn--primary { background: var(--mj-brand-primary, #2563eb); color: #fff; border-color: transparent; }
.mjo-dim__btn--danger { color: #b91c1c; border-color: #fecaca; }
.mjo-dim__btn:disabled { opacity: 0.5; cursor: not-allowed; }
.mjo-dim__toggle { display: inline-flex; align-items: center; gap: 4px; font-size: 12px; color: var(--mj-text-muted, #64748b); }
`;

@Directive()
abstract class BaseDimensionDefaultsPanel<T extends BaseEntity & { ID: string; CompanyID?: string | null }> extends BaseFormPanel<T> implements OnInit, OnChanges {
    protected readonly cdr = inject(ChangeDetectorRef);

    public Loading = false;
    public Saving = false;
    public ErrorMessage: string | null = null;
    public Dimensions: MJODimensionOption[] = [];
    public Rows: ResolvedDimensionRow[] = [];
    public NewDimensionID = '';
    public NewValueID = '';
    public EditingRowID: string | null = null;
    public EditValueID = '';
    public ShowAllValues = false;
    public HasCompanyFilter = false;

    private companyValueIDs: Set<string> | null = null;
    private lastRecordID: string | null = null;

    protected abstract get TargetEntityName(): string;
    protected abstract BuildInheritedTargets(md: Metadata): InheritanceTarget[];
    public get MissingProductDimensionWarning(): boolean {
        return false;
    }

    public ngOnInit(): void {
        void this.load();
    }

    public ngOnChanges(): void {
        const id = this.Record?.IsSaved ? String(this.Record.ID) : null;
        if (id !== this.lastRecordID) {
            void this.load();
        }
    }

    public ValuesForDimension(dimensionID: string): Array<{ ID: string; Code: string; Name: string }> {
        const dim = this.Dimensions.find((d) => d.ID.toLowerCase() === dimensionID.toLowerCase());
        return FilterDimensionValuesForCompany(dim, this.companyValueIDs, this.ShowAllValues);
    }

    public OnNewDimensionChange(): void {
        this.NewValueID = '';
    }

    public StartEdit(row: ResolvedDimensionRow): void {
        this.EditingRowID = row.ID;
        this.EditValueID = row.DimensionValueID;
    }

    public CancelEdit(): void {
        this.EditingRowID = null;
        this.EditValueID = '';
    }

    public async AddDefault(): Promise<void> {
        if (!this.Record?.IsSaved || !this.NewDimensionID || !this.NewValueID || this.Saving) return;
        this.Saving = true;
        this.ErrorMessage = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const entityInfo = md.EntityByName(this.TargetEntityName);
            if (!entityInfo) throw new Error(`Entity metadata not found for ${this.TargetEntityName}.`);
            const row = await md.GetEntityObject<mjBizAppsOrdersDimensionDefaultEntity>(
                MJO_ENTITIES.DimensionDefault,
                md.CurrentUser,
            );
            row.NewRecord();
            row.EntityID = entityInfo.ID;
            row.RecordID = this.Record.ID;
            row.DimensionID = this.NewDimensionID;
            row.DimensionValueID = this.NewValueID;
            row.Status = 'Active';
            row.StartedAt = new Date();
            if (!(await row.Save())) {
                throw new Error(row.LatestResult?.CompleteMessage || 'Could not save dimension default.');
            }
            this.NewDimensionID = '';
            this.NewValueID = '';
            await this.load(true);
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.detectChanges();
        }
    }

    public async SaveEdit(row: ResolvedDimensionRow): Promise<void> {
        if (!this.EditValueID || this.Saving) return;
        this.Saving = true;
        this.ErrorMessage = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const entity = await md.GetEntityObject<mjBizAppsOrdersDimensionDefaultEntity>(
                MJO_ENTITIES.DimensionDefault,
                md.CurrentUser,
            );
            if (!(await entity.Load(row.ID))) {
                throw new Error('Could not load the dimension default to update.');
            }
            entity.DimensionValueID = this.EditValueID;
            if (!(await entity.Save())) {
                throw new Error(entity.LatestResult?.CompleteMessage || 'Could not update dimension default.');
            }
            this.CancelEdit();
            await this.load(true);
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.detectChanges();
        }
    }

    public async EndDefault(row: ResolvedDimensionRow): Promise<void> {
        if (this.Saving) return;
        this.Saving = true;
        this.ErrorMessage = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const entity = await md.GetEntityObject<mjBizAppsOrdersDimensionDefaultEntity>(
                MJO_ENTITIES.DimensionDefault,
                md.CurrentUser,
            );
            if (!(await entity.Load(row.ID))) {
                throw new Error('Could not load the dimension default to end.');
            }
            entity.Status = 'Disabled';
            entity.EndedAt = new Date();
            if (!(await entity.Save())) {
                throw new Error(entity.LatestResult?.CompleteMessage || 'Could not end dimension default.');
            }
            await this.load(true);
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.detectChanges();
        }
    }

    protected async load(forceRefresh = false): Promise<void> {
        if (!this.Record?.IsSaved) {
            this.Rows = [];
            this.lastRecordID = null;
            this.cdr.detectChanges();
            return;
        }
        this.lastRecordID = String(this.Record.ID);
        this.Loading = true;
        this.ErrorMessage = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const user = md.CurrentUser;
            if (forceRefresh) OrdersEngine.Instance.InvalidateCache();
            const [dims, companyVals] = await Promise.all([
                GetDimensionOptions(new Date(), user),
                this.Record.CompanyID ? GetCompanyDimensionValueIDs(this.Record.CompanyID, user) : Promise.resolve(null),
                LoadOrdersEngine(Metadata.Provider, user),
            ]);
            this.Dimensions = dims;
            this.companyValueIDs = companyVals && companyVals.size > 0 ? companyVals : null;
            this.HasCompanyFilter = this.companyValueIDs !== null;

            const directEntity = md.EntityByName(this.TargetEntityName);
            this.Rows = directEntity
                ? BuildDimensionDefaultRows({
                      AllDefaults: OrdersEngine.Instance.DimensionDefaults ?? [],
                      DirectTarget: { EntityID: directEntity.ID, RecordID: this.Record.ID },
                      InheritedTargets: this.BuildInheritedTargets(md),
                      Dimensions: dims,
                  })
                : [];
            this.FormComponent?.SetSectionRowCount?.('dimensions', this.Rows.filter((r) => r.Status === 'Active').length);
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : String(err);
        } finally {
            this.Loading = false;
            this.cdr.detectChanges();
        }
    }
}

/**
 * Dimensions section on the Product form (golive #568).
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:Products:dimensions',
    metadata: {
        entity: 'MJ_BizApps_Orders: Products',
        slot: 'after-related',
        sortKey: 45,
        contributionKey: 'dimensions',
    },
})
@Component({
    selector: 'mjo-product-dimensions-panel',
    standalone: false,
    template: DIMENSIONS_PANEL_TEMPLATE,
    styles: [DIMENSIONS_PANEL_STYLES],
})
export class ProductDimensionsPanel extends BaseDimensionDefaultsPanel<mjBizAppsOrdersProductEntity> {
    protected get TargetEntityName(): string {
        return MJO_ENTITIES.Product;
    }

    public override get MissingProductDimensionWarning(): boolean {
        if (!this.Record?.IsSaved || this.Loading) return false;
        return IsMissingProductDimensionDefault(this.Rows, this.Record.Status, this.Record.IsSellableNew);
    }

    protected BuildInheritedTargets(md: Metadata): InheritanceTarget[] {
        const targets: InheritanceTarget[] = [];
        const catEntity = md.EntityByName(MJO_ENTITIES.ProductCategory);
        const typeEntity = md.EntityByName(MJO_ENTITIES.ProductType);
        const coEntity = md.EntityByName(COMPANY_ENTITY);
        if (catEntity && this.Record.ProductCategoryID) {
            targets.push({ EntityID: catEntity.ID, RecordID: this.Record.ProductCategoryID, Source: 'Category' });
        }
        if (typeEntity && this.Record.ProductTypeID) {
            targets.push({ EntityID: typeEntity.ID, RecordID: this.Record.ProductTypeID, Source: 'Product Type' });
        }
        if (coEntity && this.Record.CompanyID) {
            targets.push({ EntityID: coEntity.ID, RecordID: this.Record.CompanyID, Source: 'Company' });
        }
        return targets;
    }
}

/**
 * Dimensions section on the Product Category form (golive #568).
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:ProductCategories:dimensions',
    metadata: {
        entity: 'MJ_BizApps_Orders: Product Categories',
        slot: 'after-related',
        sortKey: 35,
        contributionKey: 'dimensions',
    },
})
@Component({
    selector: 'mjo-product-category-dimensions-panel',
    standalone: false,
    template: DIMENSIONS_PANEL_TEMPLATE,
    styles: [DIMENSIONS_PANEL_STYLES],
})
export class ProductCategoryDimensionsPanel extends BaseDimensionDefaultsPanel<mjBizAppsOrdersProductCategoryEntity> {
    protected get TargetEntityName(): string {
        return MJO_ENTITIES.ProductCategory;
    }

    protected BuildInheritedTargets(md: Metadata): InheritanceTarget[] {
        const targets: InheritanceTarget[] = [];
        const catEntity = md.EntityByName(MJO_ENTITIES.ProductCategory);
        const coEntity = md.EntityByName(COMPANY_ENTITY);
        if (catEntity && this.Record.ParentProductCategoryID) {
            targets.push({ EntityID: catEntity.ID, RecordID: this.Record.ParentProductCategoryID, Source: 'Category' });
        }
        if (coEntity && this.Record.CompanyID) {
            targets.push({ EntityID: coEntity.ID, RecordID: this.Record.CompanyID, Source: 'Company' });
        }
        return targets;
    }
}
