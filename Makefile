.PHONY: dotinit dotapply dotdiff bar-reload bar-apply qs-refresh qs-restart setup install-packages cleanup-packages update specs

DOTFILES_SOURCE := $(CURDIR)/home

dotinit:
	chezmoi init --source $(DOTFILES_SOURCE) --force

dotapply:
	chezmoi apply --source $(DOTFILES_SOURCE) --force

dotdiff:
	chezmoi diff --source $(DOTFILES_SOURCE)

bar-reload:
	bash "$(DOTFILES_SOURCE)/dot_config/niri/scripts/executable_quickshell-launcher.sh" --restart

bar-apply: dotapply
	$(MAKE) bar-reload

qs-restart: bar-reload

qs-refresh:
	chezmoi apply --recursive --source "$(DOTFILES_SOURCE)" \
		"$(HOME)/.config/quickshell/dofs" \
		"$(HOME)/.config/niri/scripts/quickshell-launcher.sh"
	$(MAKE) qs-restart

setup:
	ANSIBLE_CONFIG=ansible/ansible.cfg ansible-playbook ansible/playbook.yml -i ansible/inventory --ask-become-pass

install-packages:
	ANSIBLE_CONFIG=ansible/ansible.cfg ansible-playbook ansible/playbook.yml -i ansible/inventory --ask-become-pass --tags repos,packages,lockscreen

cleanup-packages:
	ANSIBLE_CONFIG=ansible/ansible.cfg ansible-playbook ansible/playbook.yml -i ansible/inventory --ask-become-pass --tags cleanup-packages

update:
	./scripts/maintenance/update-all.sh

specs:
	./scripts/maintenance/sysinfo.sh
