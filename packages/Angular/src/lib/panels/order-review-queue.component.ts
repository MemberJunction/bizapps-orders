import { ChangeDetectionStrategy, ChangeDetectorRef, Component, OnInit, inject } from '@angular/core';
import { LogError } from '@memberjunction/core';
import { ApprovalInboxComponent, ResolveCurrentPersonID } from '@mj-biz-apps/tasks-ng';
import {
    MJBadgeComponent,
    MJIconComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJRowTrailingDirective,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
    MJSurfaceFooterDirective,
} from '@memberjunction/ui-primitives-core/angular';

/**
 * The name of the order-review task type. Sales' `ORDER_REVIEW` (raised when a deal closes Won) and
 * Orders' `ORDERS_ORDER_REVIEW` (raised when an order hits a review trigger) both declare it, but the
 * tasks app keeps task type names unique, so a host holds whichever of the two was installed first.
 * Filtering by name lists that one row. Renaming either type so both can exist would drop the renamed
 * one from this card.
 */
export const ORDER_REVIEW_TASK_TYPE_NAME = 'Order Review';

/** The card's heading. */
export const ORDER_REVIEW_CARD_TITLE = 'Orders awaiting review';

/**
 * `mjo-order-review-queue` — the Orders home's "orders awaiting review" card
 * (bc-aidp-next-golive#442).
 *
 * Embeds the Tasks approval inbox, filtered to Order Review tasks, for the signed-in user's Person.
 * The inbox lists the open reviews assigned to that person or to a role they hold (a pipeline's
 * Close Won Assignee Role, such as Finance), links each row to its order, and records the decision
 * in place.
 *
 * Shows nothing for a user with no active Person: such a user has no assigned reviews, and the
 * home page is shared by everyone who uses Orders.
 */
@Component({
    selector: 'mjo-order-review-queue',
    standalone: true,
    imports: [
        ApprovalInboxComponent,
        MJSurfaceComponent,
        MJSurfaceBodyDirective,
        MJSurfaceFooterDirective,
        MJRowComponent,
        MJRowLeadingDirective,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJBadgeComponent,
        MJIconComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        @if (PersonID) {
            <mj-surface
                Level="base"
                [Frameless]="true"
                Padding="none"
                class="mjo-review-queue"
                aria-label="Orders awaiting review">
                <div mjSurfaceBody>
                    <!-- The type name and title are bound before the person: setting the person starts the
                         inbox's first read, which must already carry the type filter. -->
                    <bizapps-approval-inbox
                        [ApprovalTypeName]="TypeName"
                        [Title]="Title"
                        [ApproverPersonID]="PersonID">
                    </bizapps-approval-inbox>
                </div>
                <div mjSurfaceFooter>
                    <mj-row Density="xs">
                        <span mjRowLeading>
                            <mj-icon Name="info" Size="xs" Tone="info" [Decorative]="true" />
                        </span>
                        <span mjRowContent class="small muted">
                            Showing open {{ TypeName }} approvals assigned to your Person record or held roles.
                        </span>
                        <span mjRowTrailing>
                            <mj-badge Tone="info" Variant="subtle" Size="xs" Pill>{{ TypeName }}</mj-badge>
                        </span>
                    </mj-row>
                </div>
            </mj-surface>
        }
    `,
    styles: [
        `
            :host {
                display: block;
            }
            .mjo-review-queue {
                display: block;
            }
        `,
    ],
})
export class MJOOrderReviewQueueComponent implements OnInit {
    private cdr = inject(ChangeDetectorRef);

    /** The signed-in user's Person, once resolved; null when they have none. */
    public PersonID: string | null = null;
    public readonly TypeName = ORDER_REVIEW_TASK_TYPE_NAME;
    public readonly Title = ORDER_REVIEW_CARD_TITLE;

    async ngOnInit(): Promise<void> {
        try {
            this.PersonID = await ResolveCurrentPersonID();
            this.cdr.detectChanges();
        } catch (err) {
            LogError(`Orders home: could not find the signed-in user's Person for the review queue: ${err instanceof Error ? err.message : String(err)}`);
        }
    }
}
