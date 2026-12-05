# Bug: la validación del protocolo leía `sg.ingress[0]`, de modo que un security group sin reglas de entrada
# (`ingress = []`, p. ej. un SG solo de salida) hacía fallar el plan con "Invalid index".
# Requiere Terraform >= 1.7 (mock_provider).

mock_provider "aws" {
  alias = "project"
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"
}

run "sg_sin_reglas_de_entrada" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "egress-only" = {
        description = "Only outbound"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress     = []
        egress = [
          {
            from_port       = 443
            to_port         = 443
            protocol        = "tcp"
            cidr_blocks     = ["10.0.0.0/16"]
            prefix_list_ids = []
            security_groups = []
            self            = false
            description     = "HTTPS out"
          }
        ]
      }
    }
  }

  assert {
    condition     = aws_security_group.sg["egress-only"].name == "acme-demo-dev-sg-egress-only"
    error_message = "El SG sin reglas de entrada debe planificarse con su nombre estándar."
  }

  assert {
    condition     = length(aws_security_group_rule.ingress_rules) == 0
    error_message = "Sin reglas de entrada no debe haber aws_security_group_rule de ingress."
  }

  assert {
    condition     = join(",", keys(aws_security_group_rule.egress_rules)) == "egress-only_egress_0"
    error_message = "La regla de egress debe conservar su clave."
  }
}

run "sg_sin_ninguna_regla" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "empty" = {
        description = "No rules"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress     = []
        egress      = []
      }
    }
  }

  assert {
    condition     = length(aws_security_group.sg) == 1 && length(aws_security_group_rule.ingress_rules) == 0 && length(aws_security_group_rule.egress_rules) == 0
    error_message = "Un SG sin reglas debe crear solo el grupo."
  }
}

# Mezcla: un SG sin ingress y otro con ingress válido conviven.
run "mezcla_con_y_sin_ingress" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "a-out" = {
        description = "Outbound only"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress     = []
        egress      = []
      }
      "b-web" = {
        description = "Web"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress = [
          {
            from_port       = 80
            to_port         = 80
            protocol        = "tcp"
            cidr_blocks     = ["0.0.0.0/0"]
            security_groups = []
            prefix_list_ids = []
            self            = false
            description     = "HTTP"
          }
        ]
        egress = []
      }
    }
  }

  assert {
    condition     = join(",", sort(keys(aws_security_group_rule.ingress_rules))) == "b-web_ingress_0"
    error_message = "Solo el SG con ingress debe generar reglas de entrada."
  }
}

# La guarda NO debe desactivar la validación: un SG con ingress[0] inválido sigue rechazándose
# aunque otro SG del mapa no tenga reglas de entrada (mata la mutación "condición siempre true").
run "protocolo_invalido_sigue_rechazado_junto_a_sg_sin_ingress" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "a-out" = {
        description = "Outbound only"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress     = []
        egress      = []
      }
      "b-bad" = {
        description = "Bad protocol"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress = [
          {
            from_port       = 1
            to_port         = 1
            protocol        = "gre"
            cidr_blocks     = ["10.0.0.0/8"]
            security_groups = []
            prefix_list_ids = []
            self            = false
            description     = "x"
          }
        ]
        egress = []
      }
    }
  }

  expect_failures = [var.sg_config]
}
