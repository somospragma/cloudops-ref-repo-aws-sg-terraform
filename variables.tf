###########################################
########## Common variables ###############
###########################################

variable "environment" {
  type        = string
  description = "Environment where resources will be deployed"
  
  validation {
    condition     = contains(["dev", "qa", "pdn", "prod"], var.environment)
    error_message = "El entorno debe ser uno de: dev, qa, pdn, prod."
  }
}

variable "client" {
  type        = string
  description = "Client name"
  
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.client))
    error_message = "Client must contain only lowercase letters, numbers, and hyphens"
  }
}

variable "project" {
  type        = string
  description = "Project name"
  
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project))
    error_message = "Project must contain only lowercase letters, numbers, and hyphens"
  }
}

###########################################
####### Security Group variables ##########
###########################################
variable "sg_config" {
  description = "Configuración de Security Groups"
  type = map(object({
    description     = string                      # Descripción del grupo de seguridad
    vpc_id          = string                      # ID de la VPC donde se creará el grupo de seguridad
    additional_tags = optional(map(string), {})   # Etiquetas específicas para este grupo de seguridad
    ingress         = list(object({
      from_port       = number                    # Puerto de inicio para el rango
      to_port         = number                    # Puerto final para el rango
      protocol        = string                    # Protocolo (tcp, udp, icmp, icmpv6, all/-1, o número 0-255)
      cidr_blocks     = list(string)              # Lista de bloques CIDR permitidos
      security_groups = list(string)              # Lista de grupos de seguridad permitidos
      prefix_list_ids = list(string)              # Lista de IDs de prefijos permitidos
      self            = bool                      # Si el propio grupo de seguridad se permite
      description     = string                    # Descripción de la regla
    }))
    egress          = list(object({
      from_port       = number                    # Puerto de inicio para el rango
      to_port         = number                    # Puerto final para el rango
      protocol        = string                    # Protocolo (tcp, udp, icmp, icmpv6, all/-1, o número 0-255)
      cidr_blocks     = list(string)              # Lista de bloques CIDR permitidos
      prefix_list_ids = list(string)              # Lista de IDs de prefijos permitidos
      security_groups = list(string)              # Lista de grupos de seguridad permitidos
      self            = bool                      # Si el propio grupo de seguridad se permite
      description     = string                    # Descripción de la regla
    }))
  }))
  
  validation {
    condition = alltrue([
      for sg_key in keys(var.sg_config) : !startswith(sg_key, "sg-")
    ])
    error_message = "Las claves en sg_config no deben comenzar con 'sg-' para evitar confusiones con los IDs de security groups de AWS."
  }
  
  validation {
    # Tolera listas vacias de ingress/egress (alltrue([]) == true)
    condition = alltrue([
      for sg_key, sg in var.sg_config : alltrue([
        for rule in concat(sg.ingress, sg.egress) :
        contains(["-1", "all", "tcp", "udp", "icmp", "icmpv6"], lower(rule.protocol)) ||
        can(regex("^([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])$", rule.protocol))
      ])
    ])
    error_message = "El protocolo debe ser '-1', 'all', 'tcp', 'udp', 'icmp', 'icmpv6' o un número 0-255."
  }
}
