import { Component, Input } from '@angular/core';
import type { PrimitiveTone } from '@memberjunction/ui-primitives-core';

export interface MJODocHeroChip {
    Text: string;
    Kind?: 'ok' | 'draft' | 'error' | 'warn' | 'info' | 'muted' | 'on' | 'off' | '';
}

export interface MJODocHeroStat {
    Label: string;
    Value: string;
    Sub?: string;
}

export interface MJODocHeroMeta {
    Label: string;
    Value: string;
}

/**
 * Shared identity banner used by every Orders form header contribution.
 */
@Component({
    standalone: false,
    selector: 'mjo-doc-hero',
    template: `
        <mj-surface Level="bare" [Frameless]="true" Padding="none">
            <mj-card mjSurfaceBody Level="base" Elevation="sm" Padding="md" Gap="md" class="mjo-doc-hero">
                <div mjCardHeader class="mjo-doc-hero__identity">
                    <div class="mjo-doc-hero__avatar" [class.mjo-doc-hero__avatar--reverse]="ReverseAvatar">
                        <i [class]="Icon" aria-hidden="true"></i>
                    </div>
                    <div class="mjo-doc-hero__copy">
                        <div class="mjo-doc-hero__title-row">
                            <h1 class="mjo-doc-hero__title">{{ Title }}</h1>
                            @for (chip of Chips; track chip.Text) {
                                <mj-badge
                                    [Tone]="chipTone(chip.Kind)"
                                    Variant="subtle"
                                    Size="sm">
                                    {{ chip.Text }}
                                </mj-badge>
                            }
                        </div>
                        @if (Meta.length > 0) {
                            <div class="mjo-doc-hero__meta">
                                @for (item of Meta; track item.Label) {
                                    <span>{{ item.Label }}: <strong>{{ item.Value }}</strong></span>
                                }
                            </div>
                        }
                    </div>
                </div>
                @if (Stats.length > 0) {
                    <div mjCardBody class="mjo-doc-hero__stats">
                        @for (stat of Stats; track stat.Label) {
                            <div class="mjo-doc-stat">
                                <mj-metric
                                    [Label]="stat.Label"
                                    [Value]="stat.Value"
                                    Size="xs"
                                    Density="sm" />
                                @if (stat.Sub) {
                                    <span class="mjo-doc-stat__sub">{{ stat.Sub }}</span>
                                }
                            </div>
                        }
                    </div>
                }
            </mj-card>
        </mj-surface>
    `,
    styles: [
        `
            :host {
                display: block;
                margin-bottom: var(--mj-space-4);
            }
            .mjo-doc-hero__identity {
                display: flex;
                align-items: center;
                justify-content: flex-start;
                gap: var(--mj-space-4);
                min-width: 0;
            }
            .mjo-doc-hero__avatar {
                flex: none;
                width: 52px;
                height: 52px;
                border-radius: var(--mj-radius-md);
                display: flex;
                align-items: center;
                justify-content: center;
                background: color-mix(in srgb, var(--mj-brand-primary) 18%, var(--mj-bg-surface));
                color: var(--mj-brand-primary);
                font-size: var(--mj-text-lg);
            }
            .mjo-doc-hero__avatar--reverse {
                background: color-mix(in srgb, var(--mj-status-warning) 22%, var(--mj-bg-surface));
                color: var(--mj-status-warning-text);
            }
            .mjo-doc-hero__copy {
                min-width: 0;
                flex: 1;
            }
            .mjo-doc-hero__title-row {
                display: flex;
                align-items: center;
                flex-wrap: wrap;
                gap: var(--mj-space-2) var(--mj-space-3);
            }
            .mjo-doc-hero__title {
                margin: 0;
                font-size: var(--mj-text-lg);
                font-weight: var(--mj-font-bold);
                color: var(--mj-text-primary);
                line-height: var(--mj-leading-tight);
            }
            .mjo-doc-hero__meta {
                display: flex;
                flex-wrap: wrap;
                gap: var(--mj-space-3);
                margin-top: var(--mj-space-1);
                color: var(--mj-text-secondary);
                font-size: var(--mj-text-sm);
            }
            .mjo-doc-hero__stats {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(8.5rem, 1fr));
                gap: var(--mj-space-3);
            }
            .mjo-doc-stat {
                min-width: 0;
            }
            .mjo-doc-stat__sub {
                display: block;
                margin-top: var(--mj-space-0-5);
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
            }
        `,
    ],
})
export class MJODocHeroComponent {
    @Input() Title = '';
    @Input() Icon = 'fa-solid fa-tag';
    @Input() ReverseAvatar = false;
    @Input() Chips: MJODocHeroChip[] = [];
    @Input() Stats: MJODocHeroStat[] = [];
    @Input() Meta: MJODocHeroMeta[] = [];

    protected chipTone(kind?: MJODocHeroChip['Kind']): PrimitiveTone {
        switch (kind) {
            case 'ok':
            case 'on':
                return 'success';
            case 'error':
                return 'error';
            case 'warn':
                return 'warning';
            case 'info':
                return 'info';
            case 'draft':
            case 'muted':
            case 'off':
            case '':
            default:
                return 'neutral';
        }
    }
}
