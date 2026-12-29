/**
 * Human-readable failure text for an entity, shared by the order's and the line's delete paths.
 *
 * Moved out of `OrderEntityServer.ts` unchanged so `OrderLineDependents.ts` can use it without
 * importing the order class, which itself imports the line class.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { BaseEntity, ValidationErrorInfo } from '@memberjunction/core';

/**
 * Extract human-readable error messages from an entity, including its leaf/root chain,
 * LatestResult, ResultHistory, and synchronous validation.
 */
export function ExtractEntityErrorMessage(entity: BaseEntity | null | undefined): string {
    if (!entity) return 'unknown error (null entity)';
    const candidateEntities = [entity, entity.LeafEntity, entity.RootEntity].filter(Boolean);
    const messages: string[] = [];

    for (const ent of candidateEntities) {
        const latest = ent.LatestResult;
        if (latest) {
            if (latest.Message && latest.Message.trim().length > 0) {
                const trimmed = latest.Message.trim();
                if (!messages.includes(trimmed)) messages.push(trimmed);
            }
            if (latest.Error) {
                const errStr = typeof latest.Error === 'string' ? latest.Error : (latest.Error as Error).message || JSON.stringify(latest.Error);
                if (errStr && !messages.includes(errStr)) messages.push(errStr);
            }
            if (latest.Errors && latest.Errors.length > 0) {
                for (const err of latest.Errors) {
                    const field = (err as ValidationErrorInfo).Source ?? (err as { FieldName?: string }).FieldName ?? '';
                    const msg = (err as ValidationErrorInfo).Message ?? (err as { message?: string }).message ?? JSON.stringify(err);
                    const formatted = field ? `${field}: ${msg}` : msg;
                    if (formatted && !messages.includes(formatted)) messages.push(formatted);
                }
            }
        }
        for (const res of ent.ResultHistory ?? []) {
            if (!res.Success) {
                if (res.Message && res.Message.trim().length > 0 && !messages.includes(res.Message.trim())) {
                    messages.push(res.Message.trim());
                }
                if (res.Errors && res.Errors.length > 0) {
                    for (const err of res.Errors) {
                        const field = (err as ValidationErrorInfo).Source ?? (err as { FieldName?: string }).FieldName ?? '';
                        const msg = (err as ValidationErrorInfo).Message ?? (err as { message?: string }).message ?? JSON.stringify(err);
                        const formatted = field ? `${field}: ${msg}` : msg;
                        if (formatted && !messages.includes(formatted)) messages.push(formatted);
                    }
                }
            }
        }
    }

    // Also check synchronous validation directly if no messages found
    if (messages.length === 0) {
        const val = entity.Validate();
        if (!val.Success && val.Errors.length > 0) {
            for (const err of val.Errors) {
                const field = err.Source ?? '';
                const msg = err.Message ?? JSON.stringify(err);
                const formatted = field ? `${field}: ${msg}` : msg;
                if (formatted && !messages.includes(formatted)) messages.push(formatted);
            }
        }
    }

    return messages.length > 0 ? messages.join('; ') : (entity.LatestResult?.CompleteMessage ?? 'unknown error');
}
