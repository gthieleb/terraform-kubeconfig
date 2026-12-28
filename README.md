# terraform-kubeconfig

This module pulls the kubeconfig of a k3s or rke2 cluster from a master node via
SSH (`loafoe/ssh`), optionally rewrites the `server` entry and the context name,
and can store the result locally with mode `0600`.

## Requirements

- Terraform or OpenTofu `>= 1.2` (the module uses `lifecycle.precondition`)
- Provider `loafoe/ssh` `2.7.0` (declared in `provider.tf`)

## The SSH key is stored in the Terraform state

**Both inputs put the private key content into the Terraform state.** With
`private_key` the content goes straight in; with `private_key_path` the module
reads the file and passes its content to the provider, so the content is
recorded there too. The file path itself is no protection. `bastion_private_key`
lands in the state the same way. Use an encrypted, access-restricted state
backend in both cases, and treat the state like the key.

The key file has to exist until after `destroy`, because the local value is
evaluated then as well; deleting or renaming it early makes the clean-up fail.

## Usage

Inline SSH key, everything else on defaults:

```hcl
module "kubeconfig" {
  source = "git::https://github.com/gthieleb/terraform-kubeconfig.git?ref=main"

  remote_host = "10.0.0.10"
  remote_user = "rancher"
  private_key = file("~/.ssh/id_ed25519")

  kubeconfig_save_file = true
  kubeconfig_file_path = "my-cluster"
}
```

Key from a file, longer SSH timeout, saved kubeconfig:

```hcl
module "kubeconfig" {
  source = "git::https://github.com/gthieleb/terraform-kubeconfig.git?ref=main"

  remote_host      = "10.0.0.10"
  remote_user      = "rancher"
  private_key_path = "~/.ssh/id_ed25519"
  timeout          = "10m"

  kubernetes_distribution = "k3s"
  kubernetes_master_nodes = ["10.0.0.10", "10.0.0.11", "10.0.0.12"]
  kubeconfig_context_name = "production"

  kubeconfig_save_file = true
  kubeconfig_file_path = "production.yaml"
}
```

`private_key` and `private_key_path` are mutually exclusive: exactly one must be
set. A precondition fails the plan otherwise. An empty string counts as not set,
so a tfvars value or environment variable that is present but empty cannot be
mistaken for a key.

## Why the default commands use `sudo`

`/etc/rancher/k3s/k3s.yaml` and `/etc/rancher/rke2/rke2.yaml` are readable by
`root` only. Without `sudo`, reading the file fails for every SSH user other
than `root`, so both built-in commands (`k3s` and `rke2`) use `sudo cat`. The
SSH user therefore needs passwordless `sudo` on the node. The module does not
fall back to a plain `cat`, because a fallback would hide the real error and
read twice. On images without `sudo` (for example a `root`-only minimal image)
override `remote_command_list` with `cat /etc/rancher/...`.

The defaults keep `cloud-init status --wait` in front of the read. It costs
nothing on a running node and makes a fresh node wait until cloud-init has
finished. It does not wait for k3s or rke2 to be installed, so a node that is
still installing fails and the run has to be repeated.

## SSH connection

`remote_port` is passed to the provider as `port`, so a master node on a
non-default SSH port is reachable. Before this was wired up, the input was
accepted but ignored and the provider always used port 22.

`timeout` limits the whole command, `retry_delay` the pause between retries;
the provider retries until `timeout` is reached. `retry_delay = null` keeps the
provider default of ten seconds.

## Kubeconfig path handling

A value without a leading `/`, `./` or `~/` is treated as a bare file name and
lands in `~/.kube/`. A leading `~/` is expanded as given, so a full home path
is never prefixed a second time:

| `kubeconfig_file_path` | Written to |
| --- | --- |
| `production.yaml` | `~/.kube/production.yaml` |
| `~/.kube/hcloud-k3s-zwischenloesung.yaml` | `~/.kube/hcloud-k3s-zwischenloesung.yaml` |
| `/tmp/kubeconfig.yaml` | `/tmp/kubeconfig.yaml` |
| `./kubeconfig.yaml` | `./kubeconfig.yaml` (relative to the working directory) |

Before this was fixed, passing `~/.kube/hcloud-k3s-zwischenloesung.yaml`
produced `~/.kube/~/.kube/hcloud-k3s-zwischenloesung.yaml`.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `private_key` | `string` | `null` | SSH key as inline PEM content. Set either this or `private_key_path`. |
| `private_key_path` | `string` | `null` | Path to a local file holding the SSH private key. Set either this or `private_key`. |
| `timeout` | `string` | `"5m"` | Timeout for the remote SSH command, as a Go duration string (`5m`, `90s`, ...). |
| `retry_delay` | `string` | `null` | Pause between SSH retries as a Go duration string; `null` keeps the provider default (`10s`). |
| `remote_host` | `string` | – | Kubernetes master node to pull the kubeconfig from. |
| `remote_user` | `string` | `"rancher"` | SSH user on the master node. |
| `remote_port` | `string` | `"22"` | SSH port on the master node, passed to the provider as `port`. |
| `remote_command_list` | `list(string)` | `[]` | Custom commands; empty means the defaults for `kubernetes_distribution`. |
| `kubernetes_distribution` | `string` | `"k3s"` | Selects the default command list (`k3s` or `rke2`). |
| `default_remote_command_list` | `map(list(string))` | see `variables.tf` | Default commands per distribution. |
| `kubernetes_master_nodes` | `list(string)` | `[]` | Master node addresses written into the rewritten `server` entry. |
| `replace_server` | `bool` | `true` | Replace the `server` entry with all master nodes. |
| `kubeconfig_save_file` | `bool` | `false` | Write the kubeconfig to a local file. |
| `kubeconfig_file_path` | `string` | `null` | Target path; a bare name lands in `~/.kube/<name>`, `~/`, `/` and `./` paths are used as given. |
| `kubeconfig_context_name` | `string` | `null` | Additional context name to add. |
| `add_named_context` | `bool` | `false` | Add the named context instead of replacing the default one. |
| `bastion_host` | `string` | `null` | Bastion host for SSH tunnelling. |
| `bastion_user` | `string` | `null` | SSH user on the bastion host. |
| `bastion_private_key` | `string` | `null` | Private key for the bastion host. |

## Outputs

| Name | Description |
| --- | --- |
| `kubeconfig_file_path` | Path of the written kubeconfig (sensitive). |
| `kube_config` | Kubeconfig as YAML string (sensitive). |
| `config` | Kubeconfig decoded into an object (sensitive). |
| `remote_command_list` | Commands that were executed on the remote host. |
