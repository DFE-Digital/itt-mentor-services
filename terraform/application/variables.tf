variable "cluster" {
  description = "AKS cluster where this app is deployed. Either 'test' or 'production'"
}
variable "namespace" {
  description = "AKS namespace where this app is deployed"
}
variable "environment" {
  description = "Name of the deployed environment in AKS"
}
variable "azure_resource_prefix" {
  description = "Standard resource prefix. Usually s189t01 (test) or s189p01 (production)"
}
variable "config" {
  description = "The application configuration - should match the tfvars file name e.g. review, production..."
}
variable "config_short" {
  description = "Short name of the environment configuration, e.g. dv, st, pd..."
}
variable "service_name" {
  description = "Full name of the service. Lowercase and hyphen separated"
}
variable "service_short" {
  description = "Short name to identify the service. Up to 6 charcters."
}
variable "deploy_azure_backing_services" {
  default     = true
  description = "Deploy real Azure backing services like databases, as opposed to containers inside of AKS"
}
variable "enable_postgres_ssl" {
  default     = true
  description = "Enforce SSL connection from the client side"
}
variable "enable_postgres_backup_storage" {
  default     = false
  description = "Create a storage account to store database dumps"
}
variable "docker_image" {
  description = "Docker image full name to identify it in the registry. Includes docker registry, repository and tag e.g.: ghcr.io/dfe-digital/teacher-pay-calculator:673f6309fd0c907014f44d6732496ecd92a2bcd0"
}
variable "enable_monitoring" {
  default     = false
  description = "Enable monitoring and alerting"
}

variable "alert_window_size" {
  type     = string
  nullable = false
  default  = "PT5M"
  validation {
    condition     = contains(["PT1M", "PT5M", "PT15M", "PT30M", "PT1H", "PT6H", "PT12H"], var.alert_window_size)
    error_message = "The alert_window_size must be one of: PT1M, PT5M, PT15M, PT30M, PT1H, PT6H, PT12H"
  }
  description = "The period of time that is used to monitor alert activity e.g. PT1M, PT5M, PT15M, PT30M, PT1H, PT6H, PT12H. The interval between checks is adjusted accordingly."
}

variable "app_replicas" {
  description = "number of replicas of the web app"
  default     = 1
}
variable "worker_replicas" {
  description = "number of replicas of the workers"
  default     = 1
}
variable "key_vault_resource_group" {
  default     = null
  description = "The name of the key vault resorce group"
}

variable "azure_maintenance_window" {
  default = null
}
variable "postgres_flexible_server_sku" {
  default = "B_Standard_B1ms"
}
variable "postgres_enable_high_availability" {
  default = false
}
variable "azure_enable_backup_storage" {
  default = false
}
variable "enable_container_monitoring" {
  default = false
}

variable "statuscake_contact_groups" {
  default     = []
  description = "ID of the contact group in statuscake web UI"
}

variable "statuscake_alerts" {
  type = object({
    website_url    = optional(list(string), [])
    ssl_url        = optional(list(string), [])
    contact_groups = optional(list(number), [])
  })
  default = {}
}

variable "create_database" {
  description = "Create the postgres database. If false, rails must create it."
  default     = true
}

variable "commands" {
  description = "list of required docker image commands for k8s job to run"
  type        = list(string)
  default     = ["bundle"]
}

variable "arguments" {
  description = "list of required docker image arguments for k8s job to run"
  type        = list(string)
  default     = ["exec", "rails", "db:prepare"]
}

variable "job_name" {
  description = "name of the k8s job to run"
  type        = string
  default     = "migrations"
}

variable "enable_logit" {
  description = "Enable logit.io logging"
  default     = false
}

variable "run_as_non_root" {
  type        = bool
  default     = true
  description = "Whether to enforce that containers must run as non-root user"
}

locals {
  postgres_ssl_mode       = var.enable_postgres_ssl ? "require" : "disable"
  app_env_values_from_yml = yamldecode(file("${path.module}/config/${var.config}_app_env.yml"))

  ingress_domain_map = {
    INGRESS_CLAIMS_HOST     = "track-and-pay-${var.environment}.${module.cluster_data.ingress_domain}"
  }

  claims_domain_map = (
    contains(keys(local.app_env_values_from_yml), "CLAIMS_HOST") ?
    {} : { CLAIMS_HOST = local.ingress_domain_map["INGRESS_CLAIMS_HOST"] }
  )

  app_env_values = merge(
    local.app_env_values_from_yml,
    local.claims_domain_map,
    {
      BIGQUERY_AIRBYTE_DATASET   = var.airbyte_enabled ? local.gcp_dataset_name : null
      AIRBYTE_SERVER_URL         = var.airbyte_enabled ? "https://airbyte-${var.namespace}.${module.cluster_data.ingress_domain}" : null
      BIGQUERY_HIDDEN_POLICY_TAG = var.airbyte_enabled ? "projects/rugged-abacus-218110/locations/europe-west2/taxonomies/69524444121704657/policyTags/6523652585511281766" : null
      AIRBYTE_INTERNAL_DATASET   = var.airbyte_enabled ? "${local.gcp_dataset_name}_internal" : null
    }
  )

  app_resource_group_name = "${var.azure_resource_prefix}-${var.service_short}-${var.config_short}-rg"

  # If there are multiple environments per config (as in review apps), we need the environment name without hyphens.
  # e.g.
  #   production   -> pd
  #   review-12345 -> review-12345
  #
  # In this case, the `environment` variable value for review apps are only the PR number, but the code below is generic.
  # e.g.
  #   12345 -> 12345
  environment_compact = var.config == var.environment ? var.config_short : replace(var.environment, "-", "")

  # Combined with the `environment_compact` variable, this will be the name of the storage account, as storage account names don't allow hyphens.
  # e.g.
  #   production   -> [s189p01][ittms][pd]appsa       -> s189p01ittmspdappsa
  #   review-12345 -> [s189t01][ittms][rv-12345]appsa -> s189t01ittmsrv12345appsa
  azure_storage_account_name = "${var.azure_resource_prefix}${var.service_short}${local.environment_compact}appsa"
  azure_storage_access_key   = azurerm_storage_account.general_storage_account.primary_access_key
  azure_storage_container    = azurerm_storage_container.general_container.name
}

variable "postgres_version" { default = 14 }
variable "pg_airbyte_enabled" { default = false }
