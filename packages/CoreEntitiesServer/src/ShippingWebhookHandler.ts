/**
 * @fileoverview ShippingWebhookHandler — verifies carrier signatures on RAW bytes before
 * any database write, resolves the `OrderShipment` by `(ShippingProviderAccountID, TrackingNumber)`,
 * and feeds deduplicated events into `IngestCarrierEvents`.
 *
 * Mirrors `PaymentWebhookHandler` & `MountPaymentWebhook`.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { LogError, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { EscapeSQLString } from '@memberjunction/global';
import type { mjBizAppsOrdersOrderShipmentEntity } from '@mj-biz-apps/orders-entities';
import { IngestCarrierEvents } from './ShipmentService.js';
import { SanitizeShippingError } from './ShippingBehavior.js';
import { ORDER_SHIPMENT_ENTITY } from './ShippingEntityServers.js';
import { ResolveShippingDriver, ShippingProviderNotConfiguredError } from './ShippingProviderResolver.js';
import { RequireUUID } from './sql-guards.js';

export interface ShippingWebhookRequest {
    body: Uint8Array | string;
    headers: Record<string, string | undefined>;
    params: { shippingProviderAccountId: string };
    remoteIp?: string | null;
}

export interface ShippingWebhookResponse {
    status(code: number): ShippingWebhookResponse;
    json(body: unknown): void;
}

export interface HandleShippingWebhookResult {
    StatusCode: number;
    Body: Record<string, unknown>;
}

/**
 * Core handler callable directly from `ShippingWebhookExtension` AND from integration/unit tests.
 */
export async function HandleShippingWebhook(
    req: ShippingWebhookRequest,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<HandleShippingWebhookResult> {
    let accountID: string;
    try {
        accountID = RequireUUID(req.params.shippingProviderAccountId, 'shippingProviderAccountId');
    } catch {
        return { StatusCode: 400, Body: { received: false, error: 'Invalid shippingProviderAccountId' } };
    }

    const rawBody =
        typeof req.body === 'string'
            ? req.body
            : req.body instanceof Uint8Array
            ? new TextDecoder().decode(req.body)
            : String(req.body ?? '');
    if (!rawBody.trim()) {
        return { StatusCode: 400, Body: { received: false, error: 'Empty webhook payload' } };
    }

    let driver;
    try {
        const resolved = await ResolveShippingDriver(accountID, provider, user);
        driver = resolved.Driver;
    } catch (err) {
        if (err instanceof ShippingProviderNotConfiguredError) {
            return { StatusCode: 404, Body: { received: false, error: SanitizeShippingError(err) } };
        }
        LogError(`[ShippingWebhook] Could not resolve account ${accountID}: ${SanitizeShippingError(err)}`);
        return { StatusCode: 500, Body: { received: false, error: 'Could not resolve shipping provider account' } };
    }

    // 1. Verify signature BEFORE reading/writing any shipment rows!
    let parsed;
    try {
        parsed = await driver.VerifyAndParseWebhook(rawBody, req.headers, req.remoteIp);
    } catch (err) {
        return { StatusCode: 401, Body: { received: false, error: SanitizeShippingError(err) } };
    }

    if (!parsed || parsed.Events.length === 0) {
        return { StatusCode: 200, Body: { received: true, ignored: true } };
    }

    // 2. Resolve OrderShipment by (ShippingProviderAccountID, TrackingNumber)
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const shipRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `ShippingProviderAccountID = '${accountID}' AND TrackingNumber = '${EscapeSQLString(parsed.TrackingNumber)}'`,
            MaxRows: 1,
            ResultType: 'entity_object',
        },
        user,
    );
    const shipment = shipRes.Results?.[0];
    if (!shipment) {
        // Return 200 so carrier does not infinitely retry tracking numbers from external/manual shipments
        return { StatusCode: 200, Body: { received: true, matched: false, trackingNumber: parsed.TrackingNumber } };
    }

    try {
        const ing = await IngestCarrierEvents(shipment, parsed.Events, 'Webhook', driver, provider, user, {
            RequiresPollConfirmation: parsed.RequiresPollConfirmation,
        });
        return {
            StatusCode: 200,
            Body: {
                received: true,
                matched: true,
                orderShipmentId: shipment.ID,
                eventsRecorded: ing.EventsRecorded,
                statusChanged: ing.StatusChanged,
                fulfilledOrderLineIds: ing.FulfilledOrderLineIDs,
            },
        };
    } catch (err) {
        LogError(`[ShippingWebhook] Ingestion error for shipment ${shipment.ID}: ${SanitizeShippingError(err)}`);
        return { StatusCode: 500, Body: { received: false, error: 'Failed to persist tracking events' } };
    }
}

export function MountShippingWebhook(
    resolveContext: () => { provider: IMetadataProvider; user: UserInfo },
): (req: ShippingWebhookRequest, res: ShippingWebhookResponse) => Promise<void> {
    return async (req, res) => {
        const { provider, user } = resolveContext();
        const result = await HandleShippingWebhook(req, provider, user);
        res.status(result.StatusCode).json(result.Body);
    };
}
