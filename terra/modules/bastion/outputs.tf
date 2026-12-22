
# =======================================================
# BASTION MODULE - OUTPUTS
# =======================================================

output "bastion_instance_ids" {
  description = "IDs of the bastion EC2 instances"
  value       = aws_instance.bastion[*].id
}

output "bastion_public_ips" {
  description = "Public IP addresses of the bastion instances"
  value       = aws_instance.bastion[*].public_ip
}

output "bastion_public_dns" {
  description = "Public DNS names of the bastion instances"
  value       = aws_instance.bastion[*].public_dns
}

output "bastion_sg_id" {
  description = "Security group ID shared by both bastion instances"
  value       = aws_security_group.bastion.id
}
