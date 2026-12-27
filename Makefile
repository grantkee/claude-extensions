# Every Claude Code config dir this repo installs to: one per account.
# Override for a one-off: make install CONFIG_DIRS=$(HOME)/.claude
CONFIG_DIRS ?= $(HOME)/.claude $(HOME)/.claud $(HOME)/.claud3
# import* targets read from the first dir only.
PRIMARY_DIR := $(firstword $(CONFIG_DIRS))

SKILLS_REPO   := skills
AGENTS_REPO   := agents
CLAUDE_REPO   := CLAUDE.md
SETTINGS_REPO := settings.json

# skills/synced and skills/.trash belong to the harness. Excluding them keeps
# import from pulling them into the repo and --delete from removing them.
RSYNC_EXCLUDES := --exclude='.DS_Store' --exclude='__pycache__' --exclude='*.pyc' \
                  --exclude='/synced/' --exclude='/.trash/'
RSYNC_FLAGS    := -av $(RSYNC_EXCLUDES)
# Content comparison, prints only what differs.
DIFF_FLAGS     := -rlc --dry-run --delete --itemize-changes $(RSYNC_EXCLUDES)

# Loop header shared by every per-dir recipe: skips dirs that do not exist.
EACH_DIR = for dir in $(CONFIG_DIRS); do \
	[ -d "$$dir" ] || { echo "==> $$dir (not found, skipped)"; continue; }; \
	echo "==> $$dir";

# $(1): extra rsync flags for skills. Empty is additive, --delete mirrors.
# Agents are always mirrored: the directory is flat and fully repo-owned,
# so an agent removed from the repo is removed from every account.
define install_all
	@$(EACH_DIR) \
		mkdir -p "$$dir/skills" "$$dir/agents" && \
		rsync $(RSYNC_FLAGS) $(1) $(SKILLS_REPO)/ "$$dir/skills/" && \
		rsync $(RSYNC_FLAGS) --delete $(AGENTS_REPO)/ "$$dir/agents/" && \
		cp $(CLAUDE_REPO) "$$dir/CLAUDE.md" && \
		cp $(SETTINGS_REPO) "$$dir/settings.json" || exit 1; \
		for agent in $(AGENTS_REPO)/*.md; do \
			mkdir -p "$$dir/agent-memory/$$(basename "$$agent" .md)"; \
		done; \
	done
endef

.PHONY: help import import-clean install clean-install import-skill install-skill \
        import-agents install-agents import-config install-config \
        import-settings install-settings list diff

help: ## Show all targets with descriptions
	@grep -E '^[a-zA-Z_-]+:.*##' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-18s %s\n", $$1, $$2}'

import: ## Import skills, agents, and config from the first config dir into the repo (additive)
	rsync $(RSYNC_FLAGS) $(PRIMARY_DIR)/skills/ $(SKILLS_REPO)/
	rsync $(RSYNC_FLAGS) $(PRIMARY_DIR)/agents/ $(AGENTS_REPO)/
	cp $(PRIMARY_DIR)/CLAUDE.md $(CLAUDE_REPO)
	@[ ! -f "$(PRIMARY_DIR)/settings.json" ] || cp $(PRIMARY_DIR)/settings.json $(SETTINGS_REPO)

import-clean: ## Mirror the first config dir's skills, agents, and config into the repo (deletes extras)
	rsync $(RSYNC_FLAGS) --delete $(PRIMARY_DIR)/skills/ $(SKILLS_REPO)/
	rsync $(RSYNC_FLAGS) --delete $(PRIMARY_DIR)/agents/ $(AGENTS_REPO)/
	cp $(PRIMARY_DIR)/CLAUDE.md $(CLAUDE_REPO)
	@[ ! -f "$(PRIMARY_DIR)/settings.json" ] || cp $(PRIMARY_DIR)/settings.json $(SETTINGS_REPO)

install: ## Install to every config dir: skills additive, agents mirrored, CLAUDE.md and settings.json overwritten
	$(call install_all,)

clean-install: ## Mirror the repo to every config dir (also deletes extra skills) — prompts for confirmation
	@echo "This will DELETE any skills/agents not in the repo and overwrite CLAUDE.md and settings.json in:"
	@for dir in $(CONFIG_DIRS); do echo "  $$dir"; done
	@read -p "Continue? [y/N] " confirm && [ "$$confirm" = "y" ] || { echo "Aborted."; exit 1; }
	$(call install_all,--delete)

import-skill: ## Import a single skill from the first config dir (SKILL=name)
	@[ -n "$(SKILL)" ] || { echo "Usage: make import-skill SKILL=name"; exit 1; }
	@[ -d "$(PRIMARY_DIR)/skills/$(SKILL)" ] || { echo "Skill '$(SKILL)' not found in $(PRIMARY_DIR)/skills"; exit 1; }
	rsync $(RSYNC_FLAGS) $(PRIMARY_DIR)/skills/$(SKILL)/ $(SKILLS_REPO)/$(SKILL)/

install-skill: ## Install a single skill to every config dir (SKILL=name)
	@[ -n "$(SKILL)" ] || { echo "Usage: make install-skill SKILL=name"; exit 1; }
	@[ -d "$(SKILLS_REPO)/$(SKILL)" ] || { echo "Skill '$(SKILL)' not found in $(SKILLS_REPO)"; exit 1; }
	@$(EACH_DIR) \
		mkdir -p "$$dir/skills" && \
		rsync $(RSYNC_FLAGS) $(SKILLS_REPO)/$(SKILL)/ "$$dir/skills/$(SKILL)/" || exit 1; \
	done

import-agents: ## Import agents from the first config dir into the repo
	rsync $(RSYNC_FLAGS) $(PRIMARY_DIR)/agents/ $(AGENTS_REPO)/

install-agents: ## Mirror agents to every config dir (deletes agents not in the repo)
	@$(EACH_DIR) \
		mkdir -p "$$dir/agents" && \
		rsync $(RSYNC_FLAGS) --delete $(AGENTS_REPO)/ "$$dir/agents/" || exit 1; \
	done

import-config: ## Import CLAUDE.md from the first config dir into the repo
	cp $(PRIMARY_DIR)/CLAUDE.md $(CLAUDE_REPO)

install-config: ## Install CLAUDE.md to every config dir
	@$(EACH_DIR) \
		cp $(CLAUDE_REPO) "$$dir/CLAUDE.md" || exit 1; \
	done

import-settings: ## Import settings.json from the first config dir into the repo
	@[ -f "$(PRIMARY_DIR)/settings.json" ] || { echo "No settings at $(PRIMARY_DIR)/settings.json"; exit 1; }
	cp $(PRIMARY_DIR)/settings.json $(SETTINGS_REPO)

install-settings: ## Install settings.json to every config dir
	@$(EACH_DIR) \
		cp $(SETTINGS_REPO) "$$dir/settings.json" || exit 1; \
	done

list: ## List skills and agents in the repo and in every config dir
	@echo "=== Repo: skills ==="
	@ls -1 $(SKILLS_REPO)
	@echo ""
	@echo "=== Repo: agents ==="
	@ls -1 $(AGENTS_REPO)
	@for dir in $(CONFIG_DIRS); do \
		echo ""; \
		echo "=== $$dir: skills ==="; \
		ls -1 "$$dir/skills" 2>/dev/null || echo "  (none)"; \
		echo ""; \
		echo "=== $$dir: agents ==="; \
		ls -1 "$$dir/agents" 2>/dev/null || echo "  (none)"; \
	done

diff: ## Show drift between the repo and every config dir (what clean-install would change); fails if any
	@drift=0; \
	$(EACH_DIR) \
		out=$$( \
			rsync $(DIFF_FLAGS) $(SKILLS_REPO)/ "$$dir/skills/" | sed 's|^|  skills: |'; \
			rsync $(DIFF_FLAGS) $(AGENTS_REPO)/ "$$dir/agents/" | sed 's|^|  agents: |'; \
			cmp -s $(CLAUDE_REPO) "$$dir/CLAUDE.md" || echo "  CLAUDE.md differs"; \
			cmp -s $(SETTINGS_REPO) "$$dir/settings.json" || echo "  settings.json differs"; \
		); \
		if [ -n "$$out" ]; then echo "$$out"; drift=1; else echo "  in sync"; fi; \
	done; \
	[ "$$drift" = 0 ]
