/**
 * A draft line deleted ON ITS OWN takes the rows that point at it with it, in one transaction.
 *
 * The failure this pins (AIDP production, ORD-004906): deleting an order from the Orders form sent
 * one `DeletemjBizAppsOrdersOrderLine` mutation per line — the browser runs the header's related-record
 * collections as a delete graph — and the first one failed on FK_OrderLineDimension_OrderLine. Only
 * the ORDER's delete cleared a line's dependents; a line deleted by itself went straight to
 * `spDeleteOrderLine`, a bare DELETE, and every saved draft line has dimension rows.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const { mockRunView } = vi.hoisted(() => ({ mockRunView: vi.fn() }));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class {
            constructor(public readonly Provider?: unknown) {}
            RunView = (...args: unknown[]) => mockRunView(this.Provider, ...args);
        },
    };
});

vi.mock('@memberjunction/generic-database-provider', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/generic-database-provider')>();
    return { ...actual, UserCache: { Instance: { GetSystemUser: () => SYSTEM } } };
});

const SYSTEM = { ID: 'system' };
const USER = { ID: 'user-1' };
const ORDER = 'a1b2c3d4-0000-4000-8000-000000000001';
const LINE = 'a1b2c3d4-0000-4000-8000-000000000002';
const DIMENSIONS = 'MJ_BizApps_Orders: Order Line Dimensions';
const COMPONENTS = 'MJ_BizApps_Orders: Order Line Price Components';
const CHOICES = 'MJ_BizApps_Orders: Order Line Choices';
const ORDER_LINES = 'MJ_BizApps_Orders: Order Lines';
const OTHER_LINE = 'a1b2c3d4-0000-4000-8000-000000000009';

const { BaseEntity } = await import('@memberjunction/core');
const { RegisterOrderLineEditVeto } = await import('@mj-biz-apps/orders-entities');
const { OrderLineEntityServer } = await import('../OrderLineEntityServer.js');
const { MarkDependentsCleared } = await import('../OrderLineDependents.js');

type LineUnderTest = {
    Delete(): Promise<boolean>;
    LatestResult: { Success: boolean; Message: string } | null;
};

type RunViewParams = { EntityName: string; ExtraFilter?: string };

function dependentRow(label: string, log: string[], ok = true) {
    return {
        Delete: vi.fn(async () => {
            log.push(label);
            return ok;
        }),
        LatestResult: { Message: ok ? '' : `${label} refused` },
        ResultHistory: [],
        Validate: () => ({ Success: true, Errors: [] }),
    };
}

function provider(log: string[]) {
    return {
        BeginEntityTransaction: vi.fn(async () => {
            log.push('begin');
            return {
                Commit: vi.fn(async () => log.push('commit')),
                Rollback: vi.fn(async () => log.push('rollback')),
            };
        }),
    };
}

function line(opts: { log: string[]; isSaved?: boolean; canDelete?: boolean }) {
    const instance = Object.create(OrderLineEntityServer.prototype) as LineUnderTest;
    const prov = provider(opts.log);
    for (const [k, v] of Object.entries({
        OrderHeaderID: ORDER,
        ID: LINE,
        ParentOrderLineID: null,
        LineNumber: 1,
        IsSaved: opts.isSaved ?? true,
        ContextCurrentUser: USER,
        ProviderToUse: prov,
        Fields: [],
        _resultHistory: [],
        CheckPermissions: () => opts.canDelete ?? true,
    })) {
        Object.defineProperty(instance, k, { value: v, writable: true });
    }
    return { entity: instance, prov };
}

/** Answers the status read and the dependent reads by entity, and records who asked. */
function database(opts: { status?: string; rows?: Record<string, unknown[]>; failRead?: string }) {
    const asked: Array<{ entity: string; user: unknown; provider: unknown; filter?: string }> = [];
    mockRunView.mockImplementation(async (prov: unknown, params: RunViewParams, user: unknown) => {
        asked.push({ entity: params.EntityName, user, provider: prov, filter: params.ExtraFilter });
        if (params.EntityName === opts.failRead) return { Success: false, ErrorMessage: 'timeout', Results: [] };
        if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') {
            return { Success: true, Results: [{ ID: ORDER, Status: opts.status ?? 'Draft' }] };
        }
        return { Success: true, Results: opts.rows?.[params.EntityName] ?? [] };
    });
    return asked;
}

let baseDelete: ReturnType<typeof vi.spyOn>;
let log: string[];

beforeEach(() => {
    log = [];
    mockRunView.mockReset();
    baseDelete = vi.spyOn(BaseEntity.prototype, 'Delete').mockImplementation(async () => {
        log.push('line');
        return true;
    });
});

afterEach(() => {
    baseDelete.mockRestore();
    RegisterOrderLineEditVeto(null);
});

describe('a draft line deleted on its own', () => {
    it('deletes its dimension rows first, then itself, in one transaction', async () => {
        const asked = database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        const { entity, prov } = line({ log });

        expect(await entity.Delete()).toBe(true);
        expect(log).toEqual(['begin', 'dimension', 'line', 'commit']);
        const dependentReads = asked.filter((a) => a.entity !== 'MJ_BizApps_Orders: Order Headers');
        expect(dependentReads.length, 'every dependent entity is read').toBeGreaterThanOrEqual(7);
        expect(new Set(dependentReads.map((a) => a.user)), 'as the system user (golive #461)').toEqual(new Set([SYSTEM]));
        expect(new Set(asked.map((a) => a.provider)), "through the line's own provider").toEqual(new Set([prov]));
    });

    it('keeps the child-before-parent order of the shared list', async () => {
        database({
            rows: {
                [COMPONENTS]: [dependentRow('component', log)],
                [DIMENSIONS]: [dependentRow('dimension', log)],
            },
        });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(true);
        expect(log).toEqual(['begin', 'component', 'dimension', 'line', 'commit']);
    });

    it('rolls everything back when a dependent row refuses, and says which', async () => {
        database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log, false)] } });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual(['begin', 'dimension', 'rollback']);
        expect(baseDelete).not.toHaveBeenCalled();
        expect(entity.LatestResult?.Success).toBe(false);
        expect(entity.LatestResult?.Message).toContain('Order Line Dimensions');
    });

    it('rolls back when a dependent read fails, rather than reading it as "none"', async () => {
        database({ failRead: DIMENSIONS });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual(['begin', 'rollback']);
        expect(baseDelete).not.toHaveBeenCalled();
        expect(entity.LatestResult?.Message).toContain('timeout');
    });

    it("rolls back the dependents when the line's own delete fails", async () => {
        database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        baseDelete.mockImplementation(async () => {
            log.push('line');
            return false;
        });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual(['begin', 'dimension', 'line', 'rollback']);
    });
});

describe('what else points at a draft line', () => {
    it("deletes the buyer's choices with it (FK_OrderLineChoice_OrderLine)", async () => {
        database({ rows: { [CHOICES]: [dependentRow('choice', log)] } });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(true);
        expect(log).toEqual(['begin', 'choice', 'line', 'commit']);
    });

    /** A component line as the order-lines read returns it. */
    function componentLine(id: string, parent: string, label: string, ok = true) {
        return {
            ID: id,
            ParentOrderLineID: parent,
            OrderHeaderID: ORDER,
            LineNumber: label,
            DependentsCleared: false,
            Delete: vi.fn(async function (this: { DependentsCleared: boolean }) {
                log.push(`${label}${this.DependentsCleared ? '' : ' (not marked cleared)'}`);
                return ok;
            }),
            LatestResult: { Message: ok ? '' : `${label} refused` },
            ResultHistory: [],
            Validate: () => ({ Success: true, Errors: [] }),
        };
    }

    const CHILD = 'a1b2c3d4-0000-4000-8000-000000000003';
    const GRANDCHILD = 'a1b2c3d4-0000-4000-8000-000000000004';
    const ELSEWHERE = 'a1b2c3d4-0000-4000-8000-000000000005';

    it("a bundle takes the lines beneath it, children first, each with its own rows, and nobody else's", async () => {
        const asked = database({
            rows: {
                [ORDER_LINES]: [
                    componentLine(CHILD, LINE.toUpperCase(), 'child'),
                    componentLine(GRANDCHILD, CHILD, 'grandchild'),
                    componentLine(ELSEWHERE, OTHER_LINE, 'another bundle component'),
                ],
            },
        });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(true);
        expect(log).toEqual(['begin', 'grandchild', 'child', 'line', 'commit']);
        const clearedFor = (id: string) => asked.some((a) => a.entity === DIMENSIONS && a.filter?.includes(id));
        expect(clearedFor(GRANDCHILD) && clearedFor(CHILD) && clearedFor(LINE), "each line's own rows are cleared").toBe(true);
        expect(clearedFor(ELSEWHERE)).toBe(false);
        const lineRead = asked.find((a) => a.entity === ORDER_LINES);
        expect(lineRead?.user, 'read as the system user').toBe(SYSTEM);
        expect(lineRead?.filter).toContain(ORDER);
    });

    it('rolls the whole bundle back when a component refuses, and names it', async () => {
        database({
            rows: { [ORDER_LINES]: [componentLine(CHILD, LINE, 'child'), componentLine(GRANDCHILD, CHILD, 'grandchild', false)] },
        });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual(['begin', 'grandchild', 'rollback']);
        expect(baseDelete).not.toHaveBeenCalled();
        expect(entity.LatestResult?.Message).toContain('grandchild refused');
    });

    it('rolls back when the component lines cannot be read, rather than reading them as "none"', async () => {
        database({ failRead: ORDER_LINES });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual(['begin', 'rollback']);
        expect(baseDelete).not.toHaveBeenCalled();
        expect(entity.LatestResult?.Message).toContain('component lines');
    });

    it('carries BypassExternalEditVeto onto component lines only when the bundle line holds it', async () => {
        const child = componentLine(CHILD, LINE, 'child') as ReturnType<typeof componentLine> & {
            BypassExternalEditVeto?: boolean;
        };
        database({ rows: { [ORDER_LINES]: [child] } });
        const { entity } = line({ log });
        entity.BypassExternalEditVeto = true;

        expect(await entity.Delete()).toBe(true);
        expect(child.BypassExternalEditVeto).toBe(true);

        log.length = 0;
        const ordinaryChild = componentLine(CHILD, LINE, 'child') as ReturnType<typeof componentLine> & {
            BypassExternalEditVeto?: boolean;
        };
        database({ rows: { [ORDER_LINES]: [ordinaryChild] } });
        const { entity: ordinary } = line({ log });

        expect(await ordinary.Delete()).toBe(true);
        expect(ordinaryChild.BypassExternalEditVeto).toBeUndefined();
    });
});

describe('what it refuses before anything runs as the system user', () => {
    it('a line on a booked order: nothing read, nothing deleted', async () => {
        const asked = database({ status: 'Confirmed', rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        const { entity } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(log).toEqual([]);
        expect(asked.map((a) => a.entity)).toEqual(['MJ_BizApps_Orders: Order Headers']);
        expect(baseDelete).not.toHaveBeenCalled();
        expect(entity.LatestResult?.Message).toMatch(/Confirmed/);
    });

    it('a caller who may not delete the line: refused without touching its dependents', async () => {
        const asked = database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        const { entity } = line({ log, canDelete: false });

        expect(await entity.Delete()).toBe(false);
        expect(asked).toEqual([]);
        expect(log).toEqual([]);
        expect(entity.LatestResult?.Message).toMatch(/permission/i);
    });

    it('a vetoed line: the veto answers first, and is told the provider to read through', async () => {
        const seen: Array<{ Provider?: unknown }> = [];
        RegisterOrderLineEditVeto({
            MayEdit: async (ctx) => {
                seen.push(ctx);
                return 'This deal is closed.';
            },
        });
        const asked = database({});
        const { entity, prov } = line({ log });

        expect(await entity.Delete()).toBe(false);
        expect(asked).toEqual([]);
        expect(seen[0].Provider, 'so its reads join the transaction this delete runs in').toBe(prov);
    });
});

describe("the order's own cleanup", () => {
    it('does not clear twice: a line the order already cleared goes straight to its delete', async () => {
        const asked = database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        const { entity } = line({ log });
        MarkDependentsCleared(entity);

        expect(await entity.Delete()).toBe(true);
        expect(asked, 'no status read and no dependent reads').toEqual([]);
        expect(log).toEqual(['line']);
    });

    it('marks every parent leg when called on an IS-A leaf line', async () => {
        const asked = database({ rows: { [DIMENSIONS]: [dependentRow('dimension', log)] } });
        const { entity: parent } = line({ log });
        const leaf = { ISAParent: parent };
        MarkDependentsCleared(leaf);

        expect(await parent.Delete()).toBe(true);
        expect(asked, 'parent leg skips status and dependent reads too').toEqual([]);
        expect(log).toEqual(['line']);
    });

    it('an unsaved line has nothing pointing at it', async () => {
        const asked = database({});
        const { entity } = line({ log, isSaved: false });

        expect(await entity.Delete()).toBe(true);
        expect(asked).toEqual([]);
        expect(log).toEqual(['line']);
    });
});
