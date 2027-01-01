import { ChangeDetectorRef, Component, EventEmitter, OnInit, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { Metadata, type EntityInfo } from '@memberjunction/core';
import { MJO_ENTITIES } from '../../data/entity-names';
import { ToRecordOpenRequest, type RecordOpenRequest, type WorkspaceOpenEvent } from '../workspace-requests';

@Component({
    selector: 'mjo-standing-orders-page',
    standalone: true,
    imports: [CommonModule, EntityViewerModule],
    template: `
        <p class="mjo-note mjo-so-page__note">
            <i class="fa-solid fa-layer-group" aria-hidden="true"></i>
            Standing orders automatically ship each new edition along a product's
            <code>SuccessorProductID</code> chain under Free, Saved Card, or Invoice Terms billing.
            Open a record to configure line overrides, run a Dry-Run Preview, or resolve holds.
        </p>

        <div class="mjo-so-page__viewer-host">
            @if (StandingOrderEntityInfo) {
                <mj-view-workspace
                    [Entity]="StandingOrderEntityInfo"
                    [AutoSaveView]="true"
                    (OpenRecordRequested)="OnRecordOpened($event)"
                    (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                </mj-view-workspace>
            } @else {
                <div class="small muted" style="padding: 24px;">Loading standing orders...</div>
            }
        </div>
    `,
    styles: [
        `
            :host {
                display: flex;
                flex-direction: column;
                height: 100%;
                width: 100%;
                min-height: 0;
                overflow: hidden;
                padding: var(--mj-space-6);
                box-sizing: border-box;
            }
            .mjo-so-page__note {
                margin-bottom: var(--mj-space-4);
                flex-shrink: 0;
            }
            .mjo-so-page__viewer-host {
                flex: 1 1 auto;
                min-height: 500px;
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                width: 100%;
            }
        `,
    ],
})
export class MJOStandingOrdersPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    @Output() RecordOpenRequested = new EventEmitter<RecordOpenRequest>();
    @Output() RecordCreateRequested = new EventEmitter<string>();

    public StandingOrderEntityInfo: EntityInfo | null = null;

    public ngOnInit(): void {
        const md = new Metadata();
        this.StandingOrderEntityInfo = md.Entities.find((e) => e.Name === MJO_ENTITIES.StandingOrder) || null;
        this.cdr.detectChanges();
    }

    public OnRecordOpened(event: WorkspaceOpenEvent): void {
        const req = ToRecordOpenRequest(event);
        if (req) {
            this.RecordOpenRequested.emit(req);
        }
    }
}
