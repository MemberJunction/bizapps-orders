import { Component, OnInit } from '@angular/core';
import { RegisterClassEx } from '@memberjunction/global';
import { BaseFormPanel } from '@memberjunction/ng-base-forms';
import type { PrimitiveTone } from '@memberjunction/ui-primitives-core';
import type { mjBizAppsCommonOrganizationEntity } from '@mj-biz-apps/common-entities';
import type { MJOSummaryFigure } from '../panels/summary-strip.component';
import { LoadPartyOrderFigures } from './party-order-stats';

/**
 * Last-wins Organization header: Common identity + cheap order stats.
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:Organizations:header',
    priority: 10,
    metadata: {
        entity: 'MJ_BizApps_Common: Organizations',
        slot: 'before-fields',
        sortKey: 100,
        contributionKey: 'header',
        replacesSectionKey: 'organizationIdentity',
    },
})
@Component({
    standalone: false,
    selector: 'mjo-organization-header-panel',
    template: `
        <mj-surface Level="bare" [Frameless]="true" Padding="none">
            <div mjSurfaceBody>
                <bizapps-organization-identity
                    [Record]="Record"
                    [EditMode]="EditMode"
                    [FormContext]="FormContext"
                    (Navigate)="FormComponent.OnFormNavigate($event)">
                    @if (Figures.length > 0) {
                        <div class="mjo-header-figures">
                            <div class="mjo-header-figures__grid">
                                @for (figure of Figures; track figure.Label) {
                                    <mj-stat-tile
                                        Level="sunken"
                                        Elevation="none"
                                        Size="xs"
                                        [Tone]="figureTone(figure.Tone)"
                                        [Label]="figure.Label"
                                        [Value]="figure.Value"
                                        class="mjo-header-figures__tile"
                                        [class.mjo-header-figures__tile--muted]="figure.Tone === 'muted'">
                                    </mj-stat-tile>
                                }
                            </div>
                            <mj-row Density="xs" class="mjo-header-figures__note">
                                <span mjRowLeading>
                                    <mj-icon Name="info" Size="xs" Tone="neutral" [Decorative]="true" />
                                </span>
                                <span mjRowContent>Lifetime for this organization as bill-to / holder.</span>
                            </mj-row>
                        </div>
                    }
                </bizapps-organization-identity>
            </div>
        </mj-surface>
    `,
    styles: [
        `
            :host {
                display: block;
            }
            .mjo-header-figures {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
                padding-top: var(--mj-space-3);
                margin-top: var(--mj-space-3);
                border-top: 1px solid var(--mj-border-default);
            }
            .mjo-header-figures__grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(110px, 1fr));
                gap: var(--mj-space-2-5);
            }
            .mjo-header-figures__tile {
                min-width: 0;
                --mj-stat-tile-bg: var(--mj-bg-surface-sunken);
                --mj-stat-tile-radius: var(--mj-radius-md);
            }
            .mjo-header-figures__tile--muted {
                color: var(--mj-text-muted);
            }
            .mjo-header-figures__note {
                color: var(--mj-text-muted);
                font-size: var(--mj-text-xs);
                padding: 0;
                min-height: auto;
            }
        `,
    ],
})
export class OrdersOrganizationHeaderPanel extends BaseFormPanel<mjBizAppsCommonOrganizationEntity> implements OnInit {
    public Figures: MJOSummaryFigure[] = [];

    public async ngOnInit(): Promise<void> {
        if (!this.Record?.IsSaved) {
            return;
        }
        this.Figures = await LoadPartyOrderFigures(
            'organization',
            this.Record.ID,
            this.FormComponent.ProviderToUse,
            this.FormComponent.RunQueryToUse,
        );
        this.FormComponent.cdr.detectChanges();
    }

    protected figureTone(tone: MJOSummaryFigure['Tone']): PrimitiveTone {
        if (tone === 'credit') return 'success';
        return 'neutral';
    }
}
