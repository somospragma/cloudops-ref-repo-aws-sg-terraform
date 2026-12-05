# Retrocompatibilidad: con una configuración que NO usa `revoke_rules_on_delete` y con reglas de entrada
# (el único caso soportado por v1.0.2), el módulo produce los mismos nombres físicos, claves de for_each
# y atributos que en v1.0.2. Los valores esperados son literales calculados a partir del código de v1.0.2.
# Requiere Terraform >= 1.7 (mock_provider).

mock_provider "aws" {
  alias = "project"

  mock_resource "aws_security_group" {
    defaults = {
      id  = "sg-0123456789abcdef0"
      arn = "arn:aws:ec2:us-east-1:123456789012:security-group/sg-0123456789abcdef0"
    }
  }
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"

  sg_config = {
    "alb" = {
      description     = "ALB security group"
      vpc_id          = "vpc-0123456789abcdef0"
      additional_tags = { Owner = "team-a" }
      ingress = [
        {
          from_port       = 443
          to_port         = 443
          protocol        = "TCP"
          cidr_blocks     = ["0.0.0.0/0"]
          security_groups = []
          prefix_list_ids = []
          self            = false
          description     = "HTTPS"
        },
        {
          # Solo se valida el protocolo de la primera regla (comportamiento de v1.0.2, se conserva).
          from_port       = 0
          to_port         = 0
          protocol        = "50"
          cidr_blocks     = ["10.0.0.0/16"]
          security_groups = []
          prefix_list_ids = []
          self            = false
          description     = "ESP"
        }
      ]
      egress = [
        {
          from_port       = 0
          to_port         = 0
          protocol        = "-1"
          cidr_blocks     = ["0.0.0.0/0"]
          prefix_list_ids = []
          security_groups = []
          self            = false
          description     = "All outbound"
        }
      ]
    }
    "app" = {
      description = "App security group"
      vpc_id      = "vpc-0123456789abcdef0"
      ingress = [
        {
          from_port       = 8080
          to_port         = 8080
          protocol        = "tcp"
          cidr_blocks     = []
          security_groups = ["alb"]
          prefix_list_ids = []
          self            = false
          description     = "From ALB"
        }
      ]
      egress = []
    }
  }
}

run "nombres_claves_y_atributos_sin_cambios" {
  command = apply

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = join(",", sort(keys(aws_security_group.sg))) == "alb,app"
    error_message = "Las claves de for_each de los security groups cambiaron."
  }

  assert {
    condition     = aws_security_group.sg["alb"].name == "acme-demo-dev-sg-alb" && aws_security_group.sg["app"].name == "acme-demo-dev-sg-app"
    error_message = "Los nombres físicos de los security groups cambiaron."
  }

  assert {
    condition     = aws_security_group.sg["alb"].description == "ALB security group" && aws_security_group.sg["alb"].vpc_id == "vpc-0123456789abcdef0"
    error_message = "description o vpc_id cambiaron."
  }

  assert {
    condition = (
      aws_security_group.sg["alb"].tags["Name"] == "acme-demo-dev-sg-alb" &&
      aws_security_group.sg["alb"].tags["Owner"] == "team-a" &&
      length(aws_security_group.sg["alb"].tags) == 2 &&
      aws_security_group.sg["app"].tags["Name"] == "acme-demo-dev-sg-app" &&
      length(aws_security_group.sg["app"].tags) == 1
    )
    error_message = "Los tags de los security groups cambiaron."
  }

  assert {
    condition     = join(",", sort(keys(aws_security_group_rule.ingress_rules))) == "alb_ingress_0,alb_ingress_1,app_ingress_0"
    error_message = "Las claves de for_each de las reglas de ingress cambiaron."
  }

  assert {
    condition     = join(",", sort(keys(aws_security_group_rule.egress_rules))) == "alb_egress_0"
    error_message = "Las claves de for_each de las reglas de egress cambiaron."
  }

  assert {
    condition = (
      aws_security_group_rule.ingress_rules["alb_ingress_0"].type == "ingress" &&
      aws_security_group_rule.ingress_rules["alb_ingress_0"].from_port == 443 &&
      aws_security_group_rule.ingress_rules["alb_ingress_0"].to_port == 443 &&
      aws_security_group_rule.ingress_rules["alb_ingress_0"].protocol == "TCP" &&
      aws_security_group_rule.ingress_rules["alb_ingress_0"].cidr_blocks == tolist(["0.0.0.0/0"]) &&
      aws_security_group_rule.ingress_rules["alb_ingress_0"].description == "HTTPS"
    )
    error_message = "Los atributos de la regla alb_ingress_0 cambiaron."
  }

  assert {
    condition     = aws_security_group_rule.ingress_rules["alb_ingress_1"].protocol == "50"
    error_message = "Un protocolo que v1.0.2 aceptaba en una regla posterior a la primera dejó de aceptarse."
  }

  assert {
    condition     = aws_security_group_rule.ingress_rules["app_ingress_0"].source_security_group_id == "sg-0123456789abcdef0"
    error_message = "La referencia por clave a otro SG del módulo dejó de resolverse."
  }

  assert {
    condition = (
      aws_security_group_rule.egress_rules["alb_egress_0"].type == "egress" &&
      aws_security_group_rule.egress_rules["alb_egress_0"].protocol == "-1" &&
      aws_security_group_rule.egress_rules["alb_egress_0"].cidr_blocks == tolist(["0.0.0.0/0"])
    )
    error_message = "Los atributos de la regla alb_egress_0 cambiaron."
  }

  assert {
    condition     = join(",", sort(keys(output.sg_ids))) == "alb,app"
    error_message = "Las claves del output sg_ids cambiaron."
  }
}

run "revoke_rules_on_delete_sin_definir_no_se_envia" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_security_group.sg["alb"].revoke_rules_on_delete == null && aws_security_group.sg["app"].revoke_rules_on_delete == null
    error_message = "Sin definir la opción, revoke_rules_on_delete debe quedar sin valor (default del provider)."
  }
}

# Los rechazos que v1.0.2 ya producía se conservan.
run "protocolo_invalido_en_primera_regla_sigue_rechazado" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "bad" = {
        description = "Bad"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress = [
          {
            from_port       = 22
            to_port         = 22
            protocol        = "ssh"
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

run "clave_con_prefijo_sg_sigue_rechazada" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    sg_config = {
      "sg-123" = {
        description = "Bad key"
        vpc_id      = "vpc-0123456789abcdef0"
        ingress = [
          {
            from_port       = 80
            to_port         = 80
            protocol        = "tcp"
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
