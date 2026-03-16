terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "8.4.0"
    }
  }
}

provider "oci" {
  # Configuration options
  auth             = "ApiKey"
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  private_key_path = var.private_key_path
  fingerprint      = var.fingerprint
  region           = var.region
}

# --- Network stuff ---

# Set private IP address range
resource "oci_core_vcn" "main_vcn" {
  compartment_id = var.compartment_ocid
  cidr_block     = "10.0.0.0/16"
  display_name   = "main-vcn"
  dns_label      = "mainvcn"
}

# Setup gateway
resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main_vcn.id
  display_name   = "main-igw"
  enabled        = true
}

# Setup route table
resource "oci_core_route_table" "public_rt" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main_vcn.id
  display_name   = "main-public-rt"

  # Send all traffic to gateway
  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

# Setup security list (firewall rules)
resource "oci_core_security_list" "main_sl" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main_vcn.id
  display_name   = "main-security-list"

  # Allow all egress or outgoing traffic
  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  # INFO: Ingress or incoming traffic is all blocked except the following exceptions

  # Allow SSH
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 22
      max = 22
    }
  }

  # Allow HTTP
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 80
      max = 80
    }
  }
  # Allow HTTPS
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 443
      max = 443
    }
  }

  # Allow Minecraft port (TCP)
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 25560
      max = 25670
    }
  }
  # Allow Minecraft port (UDP)
  ingress_security_rules {
    protocol = "17" # UDP
    source   = "0.0.0.0/0"
    udp_options {
      min = 25560
      max = 25570
    }
  }

  # Allow Simple Voice chat ports
  ingress_security_rules {
    protocol = "17" # UDP
    source = "0.0.0.0/0"
    tcp_options {
      min = 24450
      max = 24460
    }
  }

  # Allow Minecraft Bedrock port (UDP)
  ingress_security_rules {
    protocol = "17" # UDP
    source   = "0.0.0.0/0"
    udp_options {
      min = 19130
      max = 19140
    }
  }

  # Allow crafty controller HTTPS
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 8443
      max = 8443
    }
  }
  # Allow crafty controller DYNMAP
  ingress_security_rules {
    protocol = "6" # TCP
    source   = "0.0.0.0/0"
    tcp_options {
      min = 8123
      max = 8123
    }
  }
}

# Setup compute instance's IP range
resource "oci_core_subnet" "public_subnet" {
  compartment_id    = var.compartment_ocid
  vcn_id            = oci_core_vcn.main_vcn.id
  cidr_block        = "10.0.1.0/24"
  display_name      = "ampere-public-subnet"
  dns_label         = "amperesubnet"
  route_table_id    = oci_core_route_table.public_rt.id
  security_list_ids = [oci_core_security_list.main_sl.id]
}

# --- Data ---

# Ubuntu image
data "oci_core_images" "ubuntu_arm" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04 Minimal aarch64"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

# Availability domain (which physical machine can run the server)
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# --- Storage ---

resource "oci_core_volume" "minecraft_volume" {
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[var.availability_domain_index].name
  display_name        = "minecraft-volume"
  size_in_gbs         = 150
}

# Attaches the volume to the instance below
resource "oci_core_volume_attachment" "minecraft_attachment" {
  attachment_type = "paravirtualized"
  instance_id     = oci_core_instance.ampere_instance.id
  volume_id       = oci_core_volume.minecraft_volume.id
  display_name    = "minecraft-data-attachment"
}

# --- Compute Instance ---

resource "oci_core_instance" "ampere_instance" {
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[var.availability_domain_index].name
  display_name        = "ampere-instance"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    # Max values for free tier
    ocpus         = 4
    memory_in_gbs = 24
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_arm.images[0].id
    boot_volume_size_in_gbs = 50 # 150 will be separate block volume
    boot_volume_vpus_per_gb = 10 # max free tier
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public_subnet.id
    assign_public_ip = true
    display_name     = "ampere-vnic"
  }

  metadata = {
    ssh_authorized_keys = file(var.ssh_key_path)
    user_data = base64encode(<<-EOF
      #!/bin/bash
      sudo apt update -y && sudo apt upgrade -y
      sudo apt install -y git fail2ban docker.io curl

      curl -fsSL https://get.docker.com | sh
      sudo usermod -aG docker ubuntu

      # Set the password for the main user
      echo "ubuntu:${var.user_password}" | chpasswd

      # Format the minecraft volume if it isn't already
      if ! blkid /dev/sdb; then
        mkfs.ext4 /dev/sdb
      fi

      # Mount the minecraft volume
      mkdir -p /mnt/minecraft
      mount /dev/sdb /mnt/minecraft
      # Add the volume to fstab to make it persistent
      echo '/dev/sdb /mnt/minecraft ext4 defaults 0 2' >> /etc/fstab
    EOF
    )
  }

  preserve_boot_volume = false
}

# --- Outputs ---

output "ampere_instance_id" {
  value = oci_core_instance.ampere_instance.id
}
output "ampere_instance_ip" {
  value = oci_core_instance.ampere_instance.public_ip
}
