
# =======================================================
# BASTION MODULE - VARIABLES
# =======================================================

# -------------------------
# NETWORKING
# -------------------------
variable "vpc_id" {
  description = "VPC where bastion will be launched"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public bastion subnets; the first subnet hosts the single bastion"
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_ids) > 0
    error_message = "At least one public bastion subnet must be provided."
  }
}

# -------------------------
# SECURITY
# -------------------------
variable "my_ip_cidr" {
  description = "Trusted public IP CIDR allowed to SSH into bastion"
  type        = string
}

# -------------------------
# EC2 CONFIGURATION
# -------------------------
variable "ami" {
  description = "Amazon Linux AMI ID for bastion host"
  type        = string
}

variable "instance_type" {
  description = "Instance type for bastion"
  type        = string
  default     = "t2.micro"
}

variable "key_name" {
  description = "SSH key pair name for bastion access"
  type        = string
}
