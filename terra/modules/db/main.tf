
# =======================================================
# DATABASE MODULE - PYFLEET
# =======================================================
# - Private PostgreSQL RDS primary instance
# - Multi-AZ deployment for primary database availability
# - Read replica support
# - Application access from blue and green ASGs
# - Administrative database access from bastion hosts
# - Performance Insights enabled
# =======================================================


# -------------------------
# DATABASE SECURITY GROUP
# -------------------------
resource "aws_security_group" "db_sg" {
  name        = "pyfleet-db-sg"
  description = "Security group for Pyfleet PostgreSQL database"
  vpc_id      = var.vpc_id

  # PostgreSQL access from application instances
  ingress {
    description     = "PostgreSQL access from application instances"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = var.app_security_group_ids
  }

  # PostgreSQL administrative access from bastion hosts
  ingress {
    description     = "PostgreSQL access from bastion hosts"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.bastion_security_group_id]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "pyfleet-db-sg"
  })
}


# -------------------------
# DATABASE SUBNET GROUP
# -------------------------
resource "aws_db_subnet_group" "db_subnets" {
  name       = "pyfleet-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.tags, {
    Name = "pyfleet-db-subnet-group"
  })
}


# -------------------------
# PRIMARY DATABASE
# -------------------------
resource "aws_db_instance" "primary" {
  identifier = "pyfleet-db-primary"

  allocated_storage = var.db_allocated_storage

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.db_instance_class

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.db_subnets.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]

  multi_az = var.multi_az

  publicly_accessible = false

  performance_insights_enabled = true

  backup_retention_period = 7

  skip_final_snapshot = true

  tags = merge(var.tags, {
    Role = "primary"
  })
}


# -------------------------
# READ REPLICAS
# -------------------------
resource "aws_db_instance" "replicas" {
  count = var.replica_count

  identifier     = "pyfleet-db-replica-${count.index + 1}"
  instance_class = var.db_instance_class

  engine         = "postgres"
  engine_version = var.engine_version

  db_subnet_group_name   = aws_db_subnet_group.db_subnets.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]

  publicly_accessible = false

  replicate_source_db = aws_db_instance.primary.arn

  performance_insights_enabled = true

  skip_final_snapshot = true

  tags = merge(var.tags, {
    Role = "replica-${count.index + 1}"
  })
}
