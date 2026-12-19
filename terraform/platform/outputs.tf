output "platform_nodes" {
  description = "Summary of core platform LXC containers"
  value = {
    jenkins_controller = {
      vm_id = module.jenkins_controller.vm_id
      ip    = module.jenkins_controller.ipv4_ip
    }
    jenkins_agent_docker = {
      vm_id = module.jenkins_agent_docker.vm_id
      ip    = module.jenkins_agent_docker.ipv4_ip
    }
    k3s_apps = {
      vm_id = module.k3s_apps.vm_id
      ip    = module.k3s_apps.ipv4_ip
    }
  }
}
