
# =======================================================
# BASTION MODULE - PYFLEET
# =======================================================
# - Single administrative EC2 instance
# - Deployed in a public bastion subnet
# - SSH access restricted to trusted public IP
# - Provides administrative access to private app instances
#   and private RDS database
# =======================================================


# -------------------------
# BASTION SECURITY GROUP
# -------------------------
resource "aws_security_group" "bastion" {
  name        = "bastion-sg"
  description = "Security group for Pyfleet bastion host"
  vpc_id      = var.vpc_id

  # SSH access from trusted public IP only
  ingress {
    description = "SSH from trusted administrator IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  # Outbound access to private application instances,
  # RDS database and required external services.
  egress {
    description = "Allow outbound administrative traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "pyfleet-bastion-sg"
    Project = "pyfleet"
    Role    = "bastion"
  }
}


# -------------------------
# BASTION EC2 INSTANCE
# -------------------------
resource "aws_instance" "bastion" {
  ami           = var.ami
  instance_type = var.instance_type
  key_name      = var.key_name

  # Deploy one bastion in the first public bastion subnet
  subnet_id = var.public_subnet_ids[0]

  vpc_security_group_ids = [
    aws_security_group.bastion.id
  ]

  associate_public_ip_address = true

  # Require IMDSv2
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name    = "pyfleet-bastion"
    Project = "pyfleet"
    Env     = "dev"
    Owner   = "DevOps"
    Role    = "bastion"
  }
}
