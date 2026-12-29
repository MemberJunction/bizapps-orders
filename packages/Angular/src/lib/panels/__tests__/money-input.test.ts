/**
 * A money box shows `$12,500.00` and accepts whatever a person types or pastes. These pin the
 * two halves: what the box reads back as an amount, and what it shows for one.
 */
import { describe, expect, it } from 'vitest';
import { FormatMoneyInput, ParseMoneyInput } from '../money-format';

describe('ParseMoneyInput', () => {
    it('reads an amount however it was typed', () => {
        expect(ParseMoneyInput('12500')).toBe(12500);
        expect(ParseMoneyInput('12,500')).toBe(12500);
        expect(ParseMoneyInput('$12,500.00')).toBe(12500);
        expect(ParseMoneyInput('  5600.5 ')).toBe(5600.5);
        expect(ParseMoneyInput('.5')).toBe(0.5);
        expect(ParseMoneyInput('25.')).toBe(25);
        expect(ParseMoneyInput('-85')).toBe(-85);
        expect(ParseMoneyInput('−$85.00')).toBe(-85);
    });

    it('reads an empty box, or one that holds no number, as no amount', () => {
        expect(ParseMoneyInput('')).toBeNull();
        expect(ParseMoneyInput('   ')).toBeNull();
        expect(ParseMoneyInput(null)).toBeNull();
        expect(ParseMoneyInput('abc')).toBeNull();
        expect(ParseMoneyInput('12abc')).toBeNull();
        expect(ParseMoneyInput('1.2.3')).toBeNull();
        expect(ParseMoneyInput('$')).toBeNull();
    });
});

describe('FormatMoneyInput', () => {
    it('shows an amount the way read-only amounts read', () => {
        expect(FormatMoneyInput(12500)).toBe('$12,500.00');
        expect(FormatMoneyInput(4500.5)).toBe('$4,500.50');
        expect(FormatMoneyInput(0)).toBe('$0.00');
    });

    it('shows nothing for no amount', () => {
        expect(FormatMoneyInput(null)).toBe('');
        expect(FormatMoneyInput(undefined)).toBe('');
    });

    it('round-trips through the parser', () => {
        for (const amount of [0, 0.01, 900, 1920.5, 1234.56, -85]) {
            expect(ParseMoneyInput(FormatMoneyInput(amount))).toBe(amount);
        }
    });
});
