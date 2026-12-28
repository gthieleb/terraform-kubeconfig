variable "private_key" {
  type        = string
  description = "SSH key (inline PEM content) of one of the Kubernetes master nodes. Set either this or private_key_path, never both and never none."
  default     = null
}

variable "private_key_path" {
  type        = string
  description = "Path to a local file holding the SSH private key of one of the Kubernetes master nodes. The file content is used as the key. Set either this or private_key, never both and never none."
  default     = null
}

variable "timeout" {
  type        = string
  description = "Timeout for the remote SSH command that reads the kubeconfig, as a Go duration string (for example \"5m\" or \"90s\")."
  default     = "5m"
}

variable "bastion_host" {
  type        = string
  description = "Bastion host to use for SSH tunneling"
  default     = null
}

variable "bastion_user" {
  type        = string
  description = "SSH user for the bastion host"
  default     = null
}

variable "bastion_private_key" {
  type        = string
  description = "Private key for SSH access to the bastion host"
  default     = null
}

variable "remote_host" {
  type        = string
  description = "Kubernetes Master Node to pull the kubeconfig"
}

variable "remote_user" {
  type    = string
  default = "rancher"
}

variable "remote_port" {
  type        = string
  description = "SSH port on the Kubernetes master node."
  default     = "22"
}

variable "retry_delay" {
  type        = string
  description = "Wait between SSH retries, as a Go duration string. The provider retries until timeout; null keeps its default of \"10s\"."
  default     = null
}

variable "remote_command_list" {
  description = <<EOF
    Default remote commands used to retreive the kubeconfig on the remote system. 
  EOF  
  type        = list(string)
  default     = []
}

variable "kubernetes_distribution" {
  type    = string
  default = "k3s"
}

variable "default_remote_command_list" {
  type        = map(list(string))
  description = "Default commands for kubernetes distribution"
  default = {
    "k3s"  = ["cloud-init status --wait > /dev/null && sudo cat /etc/rancher/k3s/k3s.yaml"]
    "rke2" = ["cloud-init status --wait > /dev/null && sudo cat /etc/rancher/rke2/rke2.yaml"]
  }
}

variable "kubernetes_master_nodes" {
  type        = list(string)
  description = "dns or ip address list of the master nodes"
  default     = []
}

variable "replace_server" {
  type        = bool
  description = "Replace server property"
  default     = true
}

variable "kubeconfig_save_file" {
  type    = bool
  default = false
}

variable "kubeconfig_file_path" {
  description = "Path to write local kubeconfig"
  type        = string
  default     = null
}

variable "kubeconfig_context_name" {
  type        = string
  description = "Name to use for the kubeconfig context"
  default     = null
}

variable "add_named_context" {
  type        = bool
  description = "Add a new named context instead of updating the default one"
  default     = false
}
