# Crafty controller deployment IaC

## Setup

Install and setup the [mise](https://mise.jdx.dev/installing-mise.html) tool.

> [!INFO]
> On Windows, you can use scoop or winget to install mise.
> On Linux, you can use your package manager or the mise install script.
> On MacOS, you can use homebrew or the mise install script.
> The link above should give a more comprehensive guide to installing and setting
> up mise.

With mise, you can run the command below to trust the project directories and
install the required tools.

```bash
mise trust
mise install
```

This will install the following tools:

- terraform
- oci

> [!INFO]
> View the mise.toml file for more details.

After installing the tools, mise should automatically put them in PATH when you
are in the project's directories.

> [!NOTE]
> The oci CLI application will allow you to interact with the Oracle Cloud from
> the terminal, however, it is not required for provisioning with terraform.

## Provisioning via Terraform

### Usage

Use the terraform folder to deploy the controller via Oracle Cloud's Ampere
compute instance.

Initialise the environment and install the required OCI provider using the
command below.

```bash
terraform init
```

Afterwards, fill in the required variables from the variables.tf file.
This can be done via a terraform.tfvars file, including them in the terraform
command, or by inputting them interactively.

```bash
terraform apply -var 'tenancy_ocid=...' -var 'user_ocid=...' ...
```

> [!TIP]
> You can use `terraform plan` to do a dry-run of an apply command.
> However, the `terraform apply` command waits for a confirmation anyway.

The terraform script connects to the OCI cloud via an API key, if you want
something else, you will have to modify the code.

### Mise

There is a mise task to provision the ampere instance and retry if it failed.
This can be run using the command below (assuming mise was setup).

```bash
mise run create-oracle-ampere-instance
```

At failure, the task will destroy the changes terraform made before retrying.

```bash
terraform destroy
```

### Variables

#### Required

- tenancy_ocid
- user_ocid
- private_key_path
- fingerprint
- region
- compartment_ocid
- ssh_key_path
- user_password

#### Optional

- availability_domain_index
  - defaults to 0
