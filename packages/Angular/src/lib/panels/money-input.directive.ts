/**
 * @fileoverview `mjoMoneyInput` — a text box that holds an amount of money.
 *
 * WHY NOT `type="number"`. A number box shows `12500` where every other amount on the screen
 * reads `$12,500.00`, refuses a pasted `12,500`, and changes its value on a scroll of the
 * wheel. A money box is a text box with a decimal keypad: it shows the formatted amount, selects it
 * on focus so typing replaces it, and puts the format back when focus leaves. The component still
 * owns the value: bind `[mjoMoneyValue]` to the amount (or `[value]` to `FormatMoneyInput(amount)` when
 * the box is read only on `change`) and read it with `ParseMoneyInput`.
 *
 * @module @mj-biz-apps/orders-ng
 */

import { Directive, ElementRef, HostBinding, HostListener, Input, inject } from '@angular/core';
import { FormatMoneyInput, ParseMoneyInput } from './money-format';

@Directive({ selector: 'input[mjoMoneyInput]', standalone: true })
export class MJOMoneyInputDirective {
    private readonly input = inject<ElementRef<HTMLInputElement>>(ElementRef).nativeElement;

    /** False where the same box sometimes holds something else (a percent), which is then left as typed. */
    @Input() public set mjoMoneyInput(on: boolean | '') {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        this.on = on !== false;
    }
    private on = true;

    /**
     * The amount the box holds. Bind this instead of `[value]` when the component reads the box on
     * every keystroke: the text is written only while the box does not have focus, so a model that
     * changes as the user types never rewrites what they are typing or moves the caret.
     */
    @Input() public set mjoMoneyValue(amount: number | null | undefined) {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        this.amount = amount ?? null;
        if (!this.focused) this.input.value = FormatMoneyInput(this.amount);
    }
    private amount: number | null = null;
    private focused = false;

    @HostBinding('attr.inputmode') public readonly InputMode = 'decimal';
    @HostBinding('attr.autocomplete') public readonly AutoComplete = 'off';

    @HostListener('focus')
    public OnFocus(): void {
        this.focused = true;
        this.input.select();
    }

    /** After the component's own `change` handler has read the box, show the amount the way the screen shows amounts. */
    @HostListener('blur')
    public OnBlur(): void {
        this.focused = false;
        if (!this.on) return;
        const amount = ParseMoneyInput(this.input.value);
        if (amount !== null) this.input.value = FormatMoneyInput(amount);
    }
}
