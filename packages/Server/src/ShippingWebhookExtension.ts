/**
 * @fileoverview ShippingWebhookExtension — unauthenticated raw-body webhook route
 * `POST <root>/:shippingProviderAccountId` for carrier tracking pushes (FedEx, UPS, EasyPost).
 *
 * Mirrors `PaymentWebhookExtension`:
 *   - Mounted BEFORE MJServer auth middleware (signature IS the credential).
 *   - Uses route-scoped `BodyParser.raw` so exact transmitted bytes reach HMAC verification.
 *   - Resolves MJ's system user per request via `UserCache.Instance.GetSystemUser()`.
 *
 * @module @mj-biz-apps/orders-server
 */
import BodyParser from 'body-parser';
import type { Application, Request, Response } from 'express';
import { LogError, LogStatus, Metadata, UserInfo } from '@memberjunction/core';
import { UserCache } from '@memberjunction/generic-database-provider';
import { RegisterClass } from '@memberjunction/global';
import {
    BaseServerExtension,
    type ExtensionHealthResult,
    type ExtensionInitResult,
    type ServerExtensionConfig,
} from '@memberjunction/server-extensions-core';
import { MountShippingWebhook } from '@mj-biz-apps/orders-core-entities-server';

const MAX_BODY = '2mb';

@RegisterClass(BaseServerExtension, 'OrdersShippingWebhook')
export class ShippingWebhookExtension extends BaseServerExtension {
    public async Initialize(app: Application, config: ServerExtensionConfig): Promise<ExtensionInitResult> {
        const route = `${config.RootPath.replace(/\/+$/, '')}/:shippingProviderAccountId`;

        app.post(
            route,
            BodyParser.raw({ type: 'application/json', limit: MAX_BODY }),
            async (req: Request, res: Response) => {
                const user = this.resolveSystemUser();
                if (!user) {
                    LogError(
                        '[Orders] A shipping webhook arrived but MJ system user could not be resolved; returning 500 so carrier retries.',
                    );
                    res.status(500).json({ received: false });
                    return;
                }

                const handler = MountShippingWebhook(() => ({ provider: Metadata.Provider, user }));
                await handler(
                    {
                        body: req.body,
                        headers: flattenHeaders(req.headers),
                        params: { shippingProviderAccountId: String(req.params?.shippingProviderAccountId ?? '') },
                        remoteIp: req.ip ?? req.socket?.remoteAddress ?? null,
                    },
                    res,
                );
            },
        );

        LogStatus(`[Orders] Shipping webhook route registered at POST ${route}`);
        return {
            Success: true,
            Message: 'Orders shipping webhook mounted (unauthenticated, raw body, signature-verified).',
            RegisteredRoutes: [`POST ${route}`],
        };
    }

    public async Shutdown(): Promise<void> {
        // nothing to clean up
    }

    public async HealthCheck(): Promise<ExtensionHealthResult> {
        const user = this.resolveSystemUser();
        return user
            ? { Healthy: true, Name: 'OrdersShippingWebhook' }
            : {
                  Healthy: false,
                  Name: 'OrdersShippingWebhook',
                  Details: { Reason: 'MJ system user does not resolve.' },
              };
    }

    private resolveSystemUser(): UserInfo | undefined {
        try {
            return UserCache.Instance.GetSystemUser() ?? undefined;
        } catch {
            return undefined;
        }
    }
}

function flattenHeaders(headers: Request['headers']): Record<string, string | undefined> {
    const flat: Record<string, string | undefined> = {};
    for (const [key, value] of Object.entries(headers)) {
        flat[key] = Array.isArray(value) ? value.join(',') : value;
    }
    return flat;
}

export function LoadShippingWebhookExtension(): void {
    // tree-shaking anchor
}
