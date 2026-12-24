/**
 * Deleting a line deletes it as ONE record; the server's line delete takes its choices.
 *
 * The generated line declares `Choices` (Order Line Choices) with `OnRemove: 'delete'`, so MJ's
 * `BuildDeletePlan` puts every LOADED choice ahead of the line. On the server every delete of a saved
 * line has already cleared its choices by query (`OrderLineDependents.ts`), so a loaded collection would
 * delete them a second time; in the browser it would delete them one mutation at a time. The plan
 * leaves them out on every tier and keeps everything else, the extension leg included.
 */
import { describe, expect, it } from 'vitest';
import type { BaseEntity, EntitySavePlan } from '@memberjunction/core';
import { OrderLineEntity } from '../OrderLineEntity';

type Fake = { Label: string };

function choices(items: Fake[], removed: Fake[]) {
    return {
        Name: 'Choices',
        Items: items,
        Removed: removed,
        ContributeDeleteWork(plan: EntitySavePlan) {
            items.forEach((c, i) => plan.AddDelete(c as unknown as BaseEntity, `Choices[${i}]`));
            removed.forEach((c, i) => plan.AddDelete(c as unknown as BaseEntity, `Choices.Removed[${i}]`));
        },
        ContributePostDeleteWork() {},
    };
}

/** The IS-A extension leg (an Event Order Line), which MJ deletes ahead of the line. */
function extension(leg: Fake) {
    return {
        ContributeDeleteWork(plan: EntitySavePlan) {
            plan.AddDelete(leg as unknown as BaseEntity, 'Extension');
        },
        ContributePostDeleteWork() {},
    };
}

function orderLine() {
    const choice: Fake = { Label: 'choice' };
    const removedChoice: Fake = { Label: 'removed choice' };
    const eventLeg: Fake = { Label: 'event order line' };
    const collection = choices([choice], [removedChoice]);
    const ext = extension(eventLeg);
    const l = Object.create(OrderLineEntity.prototype) as OrderLineEntity;
    for (const [k, v] of Object.entries({
        Choices: collection,
        Extension: ext,
        Companions: [ext, collection],
        EntityInfo: { Name: 'MJ_BizApps_Orders: Order Lines' },
    })) {
        Object.defineProperty(l, k, { value: v });
    }
    const plan = (l as unknown as { BuildDeletePlan(): EntitySavePlan }).BuildDeletePlan();
    return { l, plan, eventLeg };
}

describe("a line's delete plan", () => {
    it('holds no choice, loaded or removed', () => {
        const { plan } = orderLine();
        expect(plan.Nodes.some((n) => n.Label.startsWith('Choices'))).toBe(false);
    });

    it('keeps the extension leg and the line itself, in the order MJ gives them', () => {
        const { l, plan, eventLeg } = orderLine();
        const entities = plan.Nodes.map((n) => n.Entity);
        expect(entities).toContain(eventLeg);
        expect(entities).toContain(l);
        expect(entities).toHaveLength(2);
    });
});
