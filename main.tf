locals {

  remote_command_list = length(var.remote_command_list) > 0 ? var.remote_command_list : var.default_remote_command_list[var.kubernetes_distribution]

  # A bare name lands in ~/.kube/. Absolute paths ("/..."), relative paths
  # ("./...") and already expanded home paths ("~/...") are used as given; the
  # "~/" case is pathexpanded so the home directory is not prefixed twice.
  kubeconfig_file_path = (var.kubeconfig_save_file ? var.kubeconfig_file_path != null ?
    (startswith(var.kubeconfig_file_path, "/") ||
      startswith(var.kubeconfig_file_path, "./") ||
    startswith(var.kubeconfig_file_path, "~/")) ?
    pathexpand(var.kubeconfig_file_path) :
    pathexpand("~/.kube/${var.kubeconfig_file_path}") :
  pathexpand("~/.kube/${var.remote_host}-${random_integer.file_sfx.result}") : "")

  _master_nodes        = length(var.kubernetes_master_nodes) > 0 ? var.kubernetes_master_nodes : [var.remote_host]
  _master_nodes_joined = join(";", [for node in local._master_nodes : "https://${node}:6443"])

  # An empty string (a tfvars value or environment variable that is present but
  # empty) counts as "not set".
  _private_key_set      = var.private_key != null && var.private_key != ""
  _private_key_path_set = var.private_key_path != null && var.private_key_path != ""

  # Exactly one of both must be set; the precondition on ssh_sensitive_resource
  # enforces that. The key file is only read when the path is the single valid
  # source, so an invalid path cannot hide the precondition's message.
  _ssh_private_key = (
    local._private_key_path_set && !local._private_key_set
    ) ? file(pathexpand(var.private_key_path)) : (
    local._private_key_set && !local._private_key_path_set ? var.private_key : null
  )

  _kubeconfig_decoded = yamldecode(ssh_sensitive_resource.kubeconfig.result)

  # Apply server replacement if needed
  # We're using the first cluster entry as that's the standard for k3s/rke2 kubeconfig files
  # which typically only have one cluster defined. Both k3s and rke2 generate kubeconfig files
  # with exactly one cluster entry by default.
  _kubeconfig_with_server = var.replace_server ? merge(local._kubeconfig_decoded, {
    clusters = length(local._kubeconfig_decoded.clusters) > 0 ? [
      merge(local._kubeconfig_decoded.clusters[0], {
        cluster = merge(local._kubeconfig_decoded.clusters[0].cluster, {
          server = local._master_nodes_joined
        })
      })
    ] : local._kubeconfig_decoded.clusters
  }) : local._kubeconfig_decoded

  # Apply context name changes if needed
  # We're adding a new named context rather than renaming the existing one.
  # This approach has several benefits:
  # 1. It preserves the original context, which maintains compatibility with tools that expect default names
  # 2. It adds our custom named context, which is more descriptive and user-friendly
  # 3. It allows users to switch between contexts as needed using kubectl config use-context
  # 4. It's safer than replacing the original context which could break existing workflows
  # 
  _kubeconfig_with_context = var.kubeconfig_context_name != null && var.add_named_context ? (
    merge(local._kubeconfig_with_server, {
      # Add a new named context while keeping the original
      contexts = length(local._kubeconfig_with_server.contexts) > 0 ? concat(
        local._kubeconfig_with_server.contexts,
        [
          {
            name    = var.kubeconfig_context_name
            context = local._kubeconfig_with_server.contexts[0].context
          }
        ]
      ) : local._kubeconfig_with_server.contexts
    })
  ) : local._kubeconfig_with_server

  kubeconfig_content = yamlencode(local._kubeconfig_with_context)
}

resource "random_integer" "file_sfx" {
  min = 1111
  max = 9999
}

resource "ssh_sensitive_resource" "kubeconfig" {

  # The default behaviour is to run file blocks and commands at create time
  # You can also specify 'destroy' to run the commands at destroy time
  when = "create"

  bastion_host        = var.bastion_host
  bastion_user        = var.bastion_user
  bastion_private_key = var.bastion_private_key

  host        = var.remote_host
  user        = var.remote_user
  port        = var.remote_port
  private_key = local._ssh_private_key

  timeout     = var.timeout
  retry_delay = var.retry_delay

  commands = local.remote_command_list

  lifecycle {
    precondition {
      condition     = local._private_key_set != local._private_key_path_set
      error_message = "Set exactly one of private_key (inline SSH key content) or private_key_path (path to a local key file), not both and not none. Empty strings count as not set."
    }
  }

}

resource "local_sensitive_file" "kubeconfig" {
  count = var.kubeconfig_save_file ? 1 : 0

  filename        = local.kubeconfig_file_path
  content         = local.kubeconfig_content
  file_permission = "0600"
}

output "kubeconfig_file_path" {
  description = "Kubeconfig"
  sensitive   = true
  value       = local.kubeconfig_file_path
}

output "kube_config" {
  description = "Kubeconfig Encoded"
  sensitive   = true
  value       = local.kubeconfig_content
}

output "config" {
  description = "Kubeconfig Decoded from YAML"
  sensitive   = true
  value       = yamldecode(local.kubeconfig_content)
}

output "remote_command_list" {
  value = local.remote_command_list
}
