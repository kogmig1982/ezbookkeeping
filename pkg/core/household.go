package core

import (
	"os"
	"strconv"
	"strings"
)

// Configuration is read once at startup. Only the first UID owns the shared data.
type householdConfig struct {
	owner int64
	names map[int64]string
}

var household = parseHousehold(os.Getenv("EBK_HOUSEHOLD"))

func parseHousehold(raw string) householdConfig {
	var cfg householdConfig
	if raw == "" {
		return cfg
	}
	cfg.names = make(map[int64]string)
	used := make(map[string]bool)
	for _, pair := range strings.Split(raw, ",") {
		id, name, _ := strings.Cut(pair, ":")
		uid, err := strconv.ParseInt(strings.TrimSpace(id), 10, 64)
		name = strings.TrimSpace(name)
		if err != nil || uid <= 0 || name == "" || cfg.names[uid] != "" || used[name] {
			panic("invalid EBK_HOUSEHOLD: expected unique positive uid:name pairs")
		}
		if cfg.owner == 0 {
			cfg.owner = uid
		}
		cfg.names[uid] = name
		used[name] = true
	}
	return cfg
}

// GetBookkeepingUid selects a data scope, never an authentication identity.
func (c *WebContext) GetBookkeepingUid() int64 {
	uid := c.GetCurrentUid()
	if _, ok := household.names[uid]; ok {
		return household.owner
	}
	return uid
}

// TransactionActor leaves automated and historical entries unattributed.
func TransactionActor(c Context) int64 {
	if web, ok := c.(*WebContext); ok {
		return web.GetCurrentUid()
	}
	return 0
}

// CreatorLabel never exposes the household directory to another ledger.
func CreatorLabel(owner, actor int64) string {
	if owner != household.owner || actor <= 0 || owner == 0 {
		return ""
	}
	if name, ok := household.names[actor]; ok {
		return name
	}
	return "#" + strconv.FormatInt(actor, 10)
}
