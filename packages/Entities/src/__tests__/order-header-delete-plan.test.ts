/**
 * Deleting an order deletes it as ONE record; the server's order delete takes the children.
 *
 * The generated header declares its Lines, Adjustments, Charges and Checkout Answers as related-record
 * collections with `OnRemove: 'delete'`, so MJ's `BuildDeletePlan` puts every LOADED child ahead of the
 * header. In the browser that plan runs as one ordinary mutation per child, not atomically: the Orders
 * form loads its lines, so deleting an order there deleted its lines one by one, and the first one
 * failed on FK_OrderLineDimension_OrderLine (AIDP production, ORD-004906). Had the lines gone and the
 * header then failed — a deal still points at it — the order would have been left with no lines.
 *
 * `OrderEntityServer.Delete` already deletes those children, and everything that points at them, inside
 * one transaction. So the header's plan leaves them out on every tier and keeps everything else.
 */
import { describe, expect, it } from 'vitest';
import type { BaseEntity, EntitySavePlan } from '@memberjunction/core';
import { OrderHeaderEntity } from '../OrderHeaderEntity';

type Fake = { Label: string };

/** A collection companion holding `items` and `removed`, contributing what MJ's own collection does. */
function collection(name: string, items: Fake[], removed: Fake[] = []) {
    return {
        Name: name,
        Items: items,
        Removed: removed,
        ContributeDeleteWork(plan: EntitySavePlan) {
            items.forEach((child, i) => plan.AddDelete(child as unknown as BaseEntity, `${name}[${i}]`));
            removed.forEach((child, i) => plan.AddDelete(child as unknown as BaseEntity, `${name}.Removed[${i}]`));
        },
        ContributePostDeleteWork() {},
    };
}

/** An embedded peer deleted with its owner (`OnClear: 'delete'`), which runs AFTER the owner. */
function embeddedDeletedWithOwner(peer: Fake) {
    return {
        ContributeDeleteWork() {},
        ContributePostDeleteWork(plan: EntitySavePlan) {
            plan.AddDelete(peer as unknown as BaseEntity, 'InitialPaymentDetailID.OnOwnerDelete');
        },
    };
}

function order() {
    const line: Fake = { Label: 'line' };
    const removedLine: Fake = { Label: 'removed line' };
    const adjustment: Fake = { Label: 'adjustment' };
    const charge: Fake = { Label: 'charge' };
    const answer: Fake = { Label: 'answer' };
    const paymentDetail: Fake = { Label: 'payment detail' };

    const lines = collection('Lines', [line], [removedLine]);
    const adjustments = collection('Adjustments', [adjustment]);
    const charges = collection('Charges', [charge]);
    const answers = collection('CheckoutAnswers', [answer]);
    const embedded = embeddedDeletedWithOwner(paymentDetail);

    const o = Object.create(OrderHeaderEntity.prototype) as OrderHeaderEntity;
    for (const [k, v] of Object.entries({
        Lines: lines,
        Adjustments: adjustments,
        Charges: charges,
        CheckoutAnswers: answers,
        Companions: [lines, adjustments, charges, answers, embedded],
        EntityInfo: { Name: 'MJ_BizApps_Orders: Order Headers' },
    })) {
        Object.defineProperty(o, k, { value: v });
    }
    const plan = (o as unknown as { BuildDeletePlan(): EntitySavePlan }).BuildDeletePlan();
    return { o, plan, paymentDetail };
}

describe("an order's delete plan", () => {
    it('holds no line, adjustment, charge or checkout answer, loaded or removed', () => {
        const { plan } = order();
        const labels = plan.Nodes.map((n) => n.Label);
        expect(labels.some((l) => /^(Lines|Adjustments|Charges|CheckoutAnswers)/.test(l))).toBe(false);
    });

    it('starts with the header itself, deleted as one record, which the browser sends as one mutation', () => {
        const { o, plan } = order();
        expect(plan.Nodes[0].Entity).toBe(o);
        expect(plan.Nodes[0].SelfOnly).toBe(true);
    });

    it('keeps the work other companions contribute, in its place after the header', () => {
        const { o, plan, paymentDetail } = order();
        expect(plan.Nodes.map((n) => n.Entity)).toEqual([o, paymentDetail]);
    });
});
