
# =======================================================
# DATABASE MODULE - VARIABLES
# =======================================================

variable "vpc_id" {
  description = "VPC ID where the database resources will be deployed"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private database subnet IDs across Availability Zones"
  type        = list(string)
}

variable "app_security_group_ids" {
  description = "Security group IDs of the blue and green application ASGs"
  type        = list(string)
}

variable "bastion_security_group_id" {
  description = "Shared security group ID of the bastion instances"
  type        = string
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "pyfleet"
}

variable "db_username" {
  description = "Master username for the PostgreSQL database"
  type        = string
}

variable "db_password" {
  description = "Master password for the PostgreSQL database"
  type        = string
  sensitive   = true
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Allocated database storage in GB"
  type        = number
  default     = 20
}

variable "multi_az" {
  description = "Whether to enable Multi-AZ deployment for the primary database"
  type        = bool
  default     = true
}

variable "engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "15.15"
}

variable "replica_count" {
  description = "Number of PostgreSQL read replicas"
  type        = number
  default     = 1
}

variable "tags" {
  description = "Tags to apply to database resources"
  type        = map(string)
  default     = {}
}
