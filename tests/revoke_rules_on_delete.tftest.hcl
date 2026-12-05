# `revoke_rules_on_delete` opcional por security group: se transmite al recurso si se define y
# queda sin valor (default del provider) si no se define.
# Requiere Terraform >= 1.7 (mock_provider).

mock_provider "aws" {
  alias = "project"
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"

  sg_config = {
    "revoke" = {
      description            = "Revoke on delete"
      vpc_id                 = "vpc-0123456789abcdef0"
      revoke_rules_on_delete = true
      ingress = [
        {
          from_port       = 443
          to_port         = 443
          protocol        = "tcp"
          cidr_blocks     = ["10.0.0.0/16"]
          security_groups = []
          prefix_list_ids = []
          self            = false
          description     = "HTTPS"
        }
      ]
      egress = []
    }
    "keep" = {
      description            = "Explicit false"
      vpc_id                 = "vpc-0123456789abcdef0"
      revoke_rules_on_delete = false
      ingress = [
        {
          from_port       = 443
          to_port         = 443
          protocol        = "tcp"
          cidr_blocks     = ["10.0.0.0/16"]
          security_groups = []
          prefix_list_ids = []
          self            = false
          description     = "HTTPS"
        }
      ]
      egress = []
    }
    "default" = {
      description = "Not set"
      vpc_id      = "vpc-0123456789abcdef0"
      ingress = [
        {
          from_port       = 443
          to_port         = 443
          protocol        = "tcp"
          cidr_blocks     = ["10.0.0.0/16"]
          security_groups = []
          prefix_list_ids = []
          self            = false
          description     = "HTTPS"
        }
      ]
      egress = []
    }
  }
}

run "se_transmite_por_sg" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_security_group.sg["revoke"].revoke_rules_on_delete == true
    error_message = "revoke_rules_on_delete = true no se transmitió."
  }

  assert {
    condition     = aws_security_group.sg["keep"].revoke_rules_on_delete == false
    error_message = "revoke_rules_on_delete = false explícito no se transmitió."
  }

  assert {
    condition     = aws_security_group.sg["default"].revoke_rules_on_delete == null
    error_message = "Sin definir, revoke_rules_on_delete debe quedar sin valor (default del provider)."
  }
}
