variable "github_identity" {
  description = "How GitHub names your repository. The Hello workflow prints it"
  type        = string

  validation {
    condition     = can(regex("^repo:[^/*:]+/[^/*:]+$", var.github_identity))
    error_message = "Copy the whole value that the Hello workflow prints. It starts with repo: and has no * in it."
  }
}
