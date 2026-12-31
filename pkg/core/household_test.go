package core

import (
	"github.com/gin-gonic/gin"
	"testing"
)

func TestHouseholdScope(t *testing.T) {
	previous := household
	defer func() { household = previous }()
	household = parseHousehold("101:Alex,202:Sam")
	c := &WebContext{Context: &gin.Context{}}
	if c.GetBookkeepingUid() != 0 {
		t.Fatal("anonymous grant")
	}
	for actor, want := range map[int64]int64{101: 101, 202: 101, 303: 303} {
		c.SetTokenClaims(&UserTokenClaims{Uid: actor})
		if c.GetCurrentUid() != actor || c.GetBookkeepingUid() != want || TransactionActor(c) != actor {
			t.Fatal(actor)
		}
	}
	if TransactionActor(nil) != 0 || CreatorLabel(101, 202) != "Sam" || CreatorLabel(101, 0) != "" || CreatorLabel(303, 202) != "" || CreatorLabel(101, 404) != "#404" {
		t.Fatal("wrong attribution")
	}
	household = parseHousehold("")
	c.SetTokenClaims(&UserTokenClaims{Uid: 202})
	if c.GetBookkeepingUid() != 202 || CreatorLabel(101, 202) != "" {
		t.Fatal("revocation")
	}
}

func TestInvalidHousehold(t *testing.T) {
	for _, v := range []string{"abc", "-1:x", "0:x", "1: ", "1:A,1:B", "1:A,2:A", "1:A,", "999999999999999999999:A"} {
		t.Run(v, func(t *testing.T) {
			defer func() {
				if recover() == nil {
					t.Fatal("accepted invalid grant")
				}
			}()
			parseHousehold(v)
		})
	}
}
