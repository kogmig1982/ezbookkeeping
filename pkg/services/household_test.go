package services

import (
	"github.com/mayswind/ezbookkeeping/pkg/models"
	"testing"
)

func TestTransferCreator(t *testing.T) {
	s := &TransactionService{}
	source := &models.Transaction{Uid: 101, CreatedBy: 202, Type: models.TRANSACTION_DB_TYPE_TRANSFER_OUT}
	other := s.GetRelatedTransferTransaction(source)
	if other.CreatedBy != 202 || other.Uid != 101 || s.GetRelatedTransferTransaction(other).CreatedBy != 202 {
		t.Fatal("lost transfer attribution")
	}
}
