/**
 * @fileoverview Scheduled-job & workflow MJ Actions for Shipping Engine and Standing Orders:
 *   - `OrdersRetryShipmentLabelsAction` (`OrdersRetryShipmentLabelsAction`)
 *   - `OrdersPollShipmentTrackingAction` (`OrdersPollShipmentTrackingAction`)
 *   - `OrdersRunStandingOrdersAction` (`OrdersRunStandingOrdersAction`)
 *   - `OrdersPauseStandingOrdersForSignalAction` (`OrdersPauseStandingOrdersForSignalAction`)
 *
 * Each action parses inputs cleanly, defaults Preview safely, delegates to the Remote Operation /
 * service, and never throws uncaught errors back to the scheduler.
 *
 * @module @mj-biz-apps/orders-server
 */
import { BaseAction } from '@memberjunction/actions';
import type { ActionParam, ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    PauseStandingOrdersForSignalOperation,
    PollShipmentTracking,
    RetryShipmentLabels,
    RunStandingOrdersOperation,
} from '@mj-biz-apps/orders-core-entities-server';

function param(params: RunActionParams, name: string): string | null {
    const raw = params.Params?.find((p) => p.Name?.toLowerCase() === name.toLowerCase())?.Value;
    if (raw == null) return null;
    const value = String(raw).trim();
    return value.length ? value : null;
}

function parseBoolParam(raw: string | null, fallback: boolean): boolean {
    if (raw == null) return fallback;
    const v = raw.toLowerCase();
    if (['true', '1', 'yes', 'y'].includes(v)) return true;
    if (['false', '0', 'no', 'n'].includes(v)) return false;
    return fallback;
}

function setOutput(params: RunActionParams, name: string, value: unknown): void {
    const existing = params.Params?.find((p) => p.Name?.toLowerCase() === name.toLowerCase());
    if (existing) {
        existing.Value = value;
        existing.Type = 'Output';
        return;
    }
    params.Params = params.Params ?? [];
    params.Params.push({ Name: name, Value: value, Type: 'Output' } as ActionParam);
}

@RegisterClass(BaseAction, 'OrdersRetryShipmentLabelsAction')
export class OrdersRetryShipmentLabelsAction extends BaseAction {
    protected async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        try {
            if (!params.ContextUser) return { Success: false, ResultCode: 'NO_CONTEXT_USER', Message: 'ContextUser is required.' };
            const provider: IMetadataProvider = params.Provider ?? Metadata.Provider;
            const preview = parseBoolParam(param(params, 'Preview'), true);
            const maxRaw = param(params, 'MaxCount');
            const out = await RetryShipmentLabels(
                { Preview: preview, MaxCount: maxRaw ? Number(maxRaw) : undefined },
                provider,
                params.ContextUser,
            );
            setOutput(params, 'Result', out);
            return { Success: out.Success, ResultCode: out.Success ? 'SUCCESS' : 'FAILED', Message: out.Message ?? 'Done' };
        } catch (err) {
            return { Success: false, ResultCode: 'ERROR', Message: err instanceof Error ? err.message : String(err) };
        }
    }
}

@RegisterClass(BaseAction, 'OrdersPollShipmentTrackingAction')
export class OrdersPollShipmentTrackingAction extends BaseAction {
    protected async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        try {
            if (!params.ContextUser) return { Success: false, ResultCode: 'NO_CONTEXT_USER', Message: 'ContextUser is required.' };
            const provider: IMetadataProvider = params.Provider ?? Metadata.Provider;
            const preview = parseBoolParam(param(params, 'Preview'), true);
            const maxRaw = param(params, 'MaxCount');
            const out = await PollShipmentTracking(
                { Preview: preview, MaxCount: maxRaw ? Number(maxRaw) : undefined },
                provider,
                params.ContextUser,
            );
            setOutput(params, 'Result', out);
            return { Success: out.Success, ResultCode: out.Success ? 'SUCCESS' : 'FAILED', Message: out.Message ?? 'Done' };
        } catch (err) {
            return { Success: false, ResultCode: 'ERROR', Message: err instanceof Error ? err.message : String(err) };
        }
    }
}

@RegisterClass(BaseAction, 'OrdersRunStandingOrdersAction')
export class OrdersRunStandingOrdersAction extends BaseAction {
    protected async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        try {
            if (!params.ContextUser) return { Success: false, ResultCode: 'NO_CONTEXT_USER', Message: 'ContextUser is required.' };
            const provider: IMetadataProvider = params.Provider ?? Metadata.Provider;
            const preview = parseBoolParam(param(params, 'Preview'), true);
            const maxRaw = param(params, 'MaxCount');
            const asOf = param(params, 'AsOfDate') ?? undefined;
            const op = new RunStandingOrdersOperation();
            const res = await op.ExecuteServer(
                { Preview: preview, MaxCount: maxRaw ? Number(maxRaw) : undefined, AsOfDate: asOf },
                { provider, user: params.ContextUser, emitProgress: () => undefined },
            );
            setOutput(params, 'Result', res.Output);
            return {
                Success: Boolean(res.Success && res.Output?.Success),
                ResultCode: res.Success && res.Output?.Success ? 'SUCCESS' : 'FAILED',
                Message: res.ErrorMessage ?? res.Output?.Message ?? 'Done',
            };
        } catch (err) {
            return { Success: false, ResultCode: 'ERROR', Message: err instanceof Error ? err.message : String(err) };
        }
    }
}

@RegisterClass(BaseAction, 'OrdersPauseStandingOrdersForSignalAction')
export class OrdersPauseStandingOrdersForSignalAction extends BaseAction {
    protected async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        try {
            if (!params.ContextUser) return { Success: false, ResultCode: 'NO_CONTEXT_USER', Message: 'ContextUser is required.' };
            const provider: IMetadataProvider = params.Provider ?? Metadata.Provider;
            const op = new PauseStandingOrdersForSignalOperation();
            const res = await op.ExecuteServer(
                {
                    OrganizationID: param(params, 'OrganizationID'),
                    PersonID: param(params, 'PersonID'),
                    SignalType: param(params, 'SignalType') ?? 'CRMSignal',
                    Reason: param(params, 'Reason') ?? 'CRM signal received',
                    SignalID: param(params, 'SignalID') ?? '',
                    EvidenceURL: param(params, 'EvidenceURL'),
                },
                { provider, user: params.ContextUser, emitProgress: () => undefined },
            );
            setOutput(params, 'Result', res.Output);
            return {
                Success: Boolean(res.Success && res.Output?.Success),
                ResultCode: res.Success && res.Output?.Success ? 'SUCCESS' : 'FAILED',
                Message: res.ErrorMessage ?? res.Output?.Message ?? 'Done',
            };
        } catch (err) {
            return { Success: false, ResultCode: 'ERROR', Message: err instanceof Error ? err.message : String(err) };
        }
    }
}

export function LoadShippingAndStandingOrderActions(): void {
    // tree-shaking anchor
}
