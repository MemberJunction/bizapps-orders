import { Component, Input } from '@angular/core';
import type { PrimitiveTone } from '@memberjunction/ui-primitives-core';

export interface MJOOverviewFact {
    Label: string;
    Value: string;
}

export interface MJOOverviewListItem {
    Title: string;
    Detail: string;
    Badge?: string;
    BadgeKind?: 'ok' | 'info' | 'warn' | 'muted';
}

export interface MJOOverviewCard {
    Title: string;
    Icon: string;
    Span?: 1 | 2;
    Note?: string;
    Facts?: MJOOverviewFact[];
    Headers?: string[];
    Rows?: string[][];
    /** Column indexes that hold amounts or counts; they are right-aligned with tabular figures. */
    NumericColumns?: number[];
    Items?: MJOOverviewListItem[];
}

/**
 * Two-column overview card grid — the body of every Orders Overview section.
 */
@Component({
    standalone: false,
    selector: 'mjo-overview-cards',
    template: `
        <mj-surface Level="bare" [Frameless]="true" Padding="none">
            <div mjSurfaceBody class="mjo-ov">
                @for (card of Cards; track card.Title) {
                    <mj-card
                        Level="base"
                        Elevation="sm"
                        Padding="md"
                        Gap="sm"
                        class="mjo-ov-card"
                        [class.mjo-ov-card--wide]="card.Span === 2">
                        <header mjCardHeader class="mjo-ov-card__h">
                            <h3><i [class]="card.Icon" aria-hidden="true"></i>{{ card.Title }}</h3>
                        </header>
                        <div mjCardBody class="mjo-ov-card__b">
                            @if (card.Note) {
                                <p class="mjo-ov-note">{{ card.Note }}</p>
                            }
                            @if (card.Facts?.length) {
                                <div class="mjo-ov-facts">
                                    @for (fact of card.Facts; track fact.Label) {
                                        <mj-metric
                                            [Label]="fact.Label"
                                            [Value]="fact.Value"
                                            Size="xs"
                                            Density="sm"
                                            class="mjo-ov-fact" />
                                    }
                                </div>
                            }
                            @if (card.Headers?.length && card.Rows) {
                                @if (card.Rows.length === 0) {
                                    <mj-empty-state Size="inline" Message="None yet" />
                                } @else {
                                    <table class="mjo-ov-table">
                                        <thead>
                                            <tr>
                                                @for (h of card.Headers; track h; let i = $index) {
                                                    <th [class.num]="card.NumericColumns?.includes(i)">{{ h }}</th>
                                                }
                                            </tr>
                                        </thead>
                                        <tbody>
                                            @for (row of card.Rows; track $index) {
                                                <tr>
                                                    @for (cell of row; track $index; let i = $index) {
                                                        <td [class.num]="card.NumericColumns?.includes(i)">{{ cell }}</td>
                                                    }
                                                </tr>
                                            }
                                        </tbody>
                                    </table>
                                }
                            }
                            @if (card.Items) {
                                @if (card.Items.length === 0) {
                                    <mj-empty-state Size="inline" Message="None yet" />
                                } @else {
                                    @for (item of card.Items; track item.Title + item.Detail) {
                                        <mj-row Density="sm" class="mjo-ov-row">
                                            <div mjRowContent class="mjo-ov-row__copy">
                                                <h4>{{ item.Title }}</h4>
                                                <p>{{ item.Detail }}</p>
                                            </div>
                                            @if (item.Badge) {
                                                <span mjRowTrailing>
                                                    <mj-badge
                                                        [Tone]="badgeTone(item.BadgeKind)"
                                                        Variant="subtle"
                                                        Size="xs"
                                                        Pill>
                                                        {{ item.Badge }}
                                                    </mj-badge>
                                                </span>
                                            }
                                        </mj-row>
                                    }
                                }
                            }
                        </div>
                    </mj-card>
                }
            </div>
        </mj-surface>
    `,
    styles: [
        `
            :host {
                display: block;
            }
            .mjo-ov {
                display: grid;
                grid-template-columns: 1fr 1fr;
                gap: var(--mj-space-4);
            }
            .mjo-ov-card {
                min-width: 0;
            }
            .mjo-ov-card--wide {
                grid-column: 1 / -1;
            }
            .mjo-ov-card__h h3 {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-bold);
                color: var(--mj-text-primary);
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
            }
            .mjo-ov-card__h i {
                color: var(--mj-brand-primary);
                font-size: var(--mj-text-xs);
            }
            .mjo-ov-card__b {
                gap: var(--mj-space-3);
            }
            .mjo-ov-note {
                margin: 0;
                font-size: var(--mj-text-sm);
                color: var(--mj-text-secondary);
                line-height: var(--mj-leading-normal);
            }
            .mjo-ov-facts {
                display: grid;
                grid-template-columns: 1fr 1fr;
                gap: var(--mj-space-3) var(--mj-space-4);
                --mj-metric-xs-font-size: var(--mj-text-sm);
            }
            .mjo-ov-fact {
                min-width: 0;
            }
            .mjo-ov-table {
                width: 100%;
                border-collapse: collapse;
                font-size: var(--mj-text-sm);
            }
            .mjo-ov-table th {
                text-align: left;
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-bold);
                letter-spacing: var(--mj-tracking-wide);
                text-transform: uppercase;
                color: var(--mj-text-muted);
                padding: var(--mj-space-1-5) var(--mj-space-2);
                border-bottom: 1px solid var(--mj-border-default);
            }
            .mjo-ov-table td {
                padding: var(--mj-space-2);
                border-bottom: 1px solid var(--mj-border-subtle);
                color: var(--mj-text-secondary);
            }
            .mjo-ov-table tr:last-child td {
                border-bottom: 0;
            }
            .mjo-ov-table .num {
                text-align: right;
                font-variant-numeric: tabular-nums;
                white-space: nowrap;
            }
            .mjo-ov-row {
                border-bottom: 1px solid var(--mj-border-subtle);
                border-radius: 0;
                padding-inline: 0;
            }
            .mjo-ov-row:last-child {
                border-bottom: 0;
            }
            .mjo-ov-row__copy h4 {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
            }
            .mjo-ov-row__copy p {
                margin: var(--mj-space-0-5) 0 0;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }
            @media (max-width: 800px) {
                .mjo-ov,
                .mjo-ov-facts {
                    grid-template-columns: 1fr;
                }
                .mjo-ov-card--wide {
                    grid-column: auto;
                }
            }
        `,
    ],
})
export class MJOOverviewCardsComponent {
    @Input() Cards: MJOOverviewCard[] = [];

    protected badgeTone(kind?: MJOOverviewListItem['BadgeKind']): PrimitiveTone {
        switch (kind) {
            case 'ok':
                return 'success';
            case 'warn':
                return 'warning';
            case 'muted':
                return 'neutral';
            case 'info':
            default:
                return 'info';
        }
    }
}
