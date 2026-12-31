import { expect, it } from 'vitest';
import { Transaction, type TransactionInfoResponse } from '../../models/transaction.ts';

it('keeps creator labels for display only and accepts historical rows', () => {
    const row = { creatorLabel: 'Sam' } as TransactionInfoResponse;
    expect(Transaction.of(row).creatorLabel).toBe('Sam');
    expect(Transaction.of({} as TransactionInfoResponse).creatorLabel).toBeUndefined();
});
