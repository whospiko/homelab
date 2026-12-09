# 📋 Phase 1 Checklist: The Core Loop

**Exit Criterion for Phase 1:** A developer pushes code to Gitea, Jenkins automatically sees it, spins up a Docker agent, runs a test pipeline, and reports the status back to Gitea—with zero manual clicking.

## 🏗️ Task 1: Provision the Guests (Terraform)

- [ ] `git-forge` (CT 202): 2 vCPU / 2 GB RAM / IP `192.168.100.51`
- [ ] `jenkins-controller` (CT 203): 2 vCPU / 3 GB RAM / IP `192.168.100.52`
- [ ] `jenkins-agent-docker` (CT 204): 2 vCPU / 2 GB RAM / IP `192.168.100.53`
- [ ] **Special Terraform config:** The agent container will need `nesting = true` and `keyctl = true` in its features so it can run Docker inside an unprivileged LXC.
- [ ] Run `terraform apply` and verify all three containers are running in the Proxmox UI.

## ⚙️ Task 2: Configure the Git Forge (Ansible)

- [ ] Create an Ansible inventory file mapping the new IPs.
- [ ] Write an Ansible role to install Gitea (using SQLite as the database to keep it lightweight for now).
- [ ] Verify Gitea is accessible at `http://192.168.100.51:3000`.
- [ ] Complete the initial Gitea web setup and create an admin user.

## 🧠 Task 3: Configure the Jenkins Controller (Ansible)

- [ ] Write an Ansible role to install Java 17 and Jenkins.
- [ ] **Crucial production rule:** Configure Jenkins with 0 executors. It is a controller only; it must not run builds.
- [ ] Install essential Jenkins plugins via the CLI or UI (Git, Docker Pipeline, Pipeline, Gitea).
- [ ] Verify Jenkins is accessible at `http://192.168.100.52:8080`.

## 💪 Task 4: Configure the Jenkins Agent (Ansible)

- [ ] Write an Ansible role to install Docker on the `jenkins-agent-docker` container.
- [ ] Create a dedicated `jenkins` user on the agent.
- [ ] Generate SSH keys on the Jenkins Controller, and authorize them on the Agent. (This allows the controller to SSH into the agent to delegate builds.)

## 🔗 Task 5: Connect the Core Loop

- [ ] In Jenkins, add `jenkins-agent-docker` as a permanent node (launch method: SSH).
- [ ] In Jenkins, add the Gitea IP and credentials so it can clone repositories.
- [ ] In Gitea, create a new repository (e.g., `hello-devsecops`).
- [ ] Create a simple `Jenkinsfile` in that repository.
- [ ] In Gitea, configure a webhook to trigger Jenkins on push.

---

# Task 1: Provision the Guests (Terraform)


## Create the Terraform File

Still inside your automation container (~/terraform/lab), create a new file:

```bash
nano core-loop.tf
```
Paste the following code. I have configured the IPs, RAM, and crucially, added nesting = true and keyctl = true to the Docker agent so it can run containers inside the LXC.

## Deploy the Infrastructure

terraform init
terraform plan
terraform apply

## Verify

1. Open the Proxmox UI. You should see CT 202, CT 203, and CT 204 created and running.

2. From your laptop terminal, try to ping them to verify network routing:

ping 192.168.100.51
ping 192.168.100.52
ping 192.168.100.53

3. Try to SSH into one of them from your laptop (if you added your public key):

ssh root@192.168.100.51


# Task 2: Configure the Git Forge (Ansible)

## Create the Inventory File

Ansible needs to know which servers to talk to. Create an inventory file:

```bash
nano inventory.ini
```
Paste this exactly:

```ini
[forge]
git-forge ansible_host=192.168.100.51

[all:vars]
ansible_user=root
ansible_ssh_common_args='-o StrictHostKeyChecking=no'

```
(Save and exit: Ctrl+O, Enter, Ctrl+X).

## Write the Gitea Playbook


This playbook will update the system, install prerequisites (Git, SQLite), download the Gitea binary, set up a dedicated git user, and configure a Systemd service so Gitea runs in the background.

Create the playbook file:

```bash
nano gitea.yml
```

Paste this code:

```yaml
---
- name: Install and Configure Gitea
  hosts: forge
  become: true
  vars:
    gitea_version: "1.22.1"
    
  tasks:
    - name: Update apt cache and install prerequisites
      apt:
        name:
          - git
          - sqlite3
          - curl
          - wget
        state: present
        update_cache: yes

    - name: Create git user
      user:
        name: git
        shell: /bin/bash
        create_home: yes
        system: yes

    - name: Download Gitea binary
      get_url:
        url: "https://dl.gitea.com/gitea/{{ gitea_version }}/gitea-{{ gitea_version }}-linux-amd64"
        dest: /usr/local/bin/gitea
        mode: '0755'
        owner: root
        group: root
      # This prevents downloading it again if it already exists
      args:
        creates: /usr/local/bin/gitea

    - name: Create required directories for Gitea
      file:
        path: "{{ item }}"
        state: directory
        owner: git
        group: git
        mode: '0750'
      loop:
        - /var/lib/gitea/custom
        - /var/lib/gitea/data
        - /var/lib/gitea/log
        - /etc/gitea

    - name: Create Gitea systemd service file
      copy:
        dest: /etc/systemd/system/gitea.service
        content: |
          [Unit]
          Description=Gitea (Git with a cup of tea)
          After=syslog.target
          After=network.target

          [Service]
          RestartSec=2s
          Type=simple
          User=git
          Group=git
          WorkingDirectory=/var/lib/gitea/
          ExecStart=/usr/local/bin/gitea web --config /etc/gitea/app.ini
          Restart=always
          Environment=USER=git HOME=/home/git GITEA_WORK_DIR=/var/lib/gitea

          [Install]
          WantedBy=multi-user.target

    - name: Reload systemd and start Gitea
      systemd:
        name: gitea
        state: started
        enabled: yes
        daemon_reload: yes
```

## Run the Playbook


Now, tell Ansible to execute the playbook:

```bash
ansible-playbook -i inventory.ini gitea.yml
```

What to expect: You should see Ansible output showing TASK [Gathering Facts], TASK [Update apt cache...], and if everything succeeds, you'll see a green PLAY RECAP showing failed=0.

## Complete the Gitea Web Setup

The Gitea service is now running, but it needs its initial configuration.

1. Open your laptop's web browser and go to: http://192.168.100.51:3000

2. You will see the Gitea initial configuration page.

3. Scroll down to the bottom. (You don't need to change any settings; it will automatically use SQLite and default paths).

4. Important: Look for the section called "Administrator Account Settings".

5. Click the arrow to expand it, and create your admin username, password, and email.

6. Click "Install Gitea".

7. You will be redirected to the login page. Log in with your new admin account!



# Task 3: Configure the Jenkins Controller (Ansible)

## Update the Ansible Inventory


We need to tell Ansible about the new server.



open your inventory file:

```bash
nano inventory.ini
```
Add the [jenkins_controller] group so it looks like this:

```ini
[forge]
git-forge ansible_host=192.168.100.51

[jenkins_controller]
jenkins-controller ansible_host=192.168.100.52

[all:vars]
ansible_user=root
ansible_ssh_common_args='-o StrictHostKeyChecking=no'
```

## Write the Jenkins Playbook

in ansible jenkins.yml

## Run the Playbook

```
ansible-playbook -i inventory.ini jenkins.yml
```
What to expect: Ansible will take a minute or two to download and install Java and Jenkins. If successful, the bottom of the output should say failed=0.


# Task 4: Configure the Jenkins Agent (Ansible)

## Update the Ansible Inventory

In your automation container (~/ansible/homelab), open the inventory file:

```bash
nano inventory.ini
```
Add the [jenkins_agent] group:

```ini
[forge]
git-forge ansible_host=192.168.100.51

[jenkins_controller]
jenkins-controller ansible_host=192.168.100.52

[jenkins_agent]
jenkins-agent-docker ansible_host=192.168.100.53

[all:vars]
ansible_user=root
ansible_ssh_common_args='-o StrictHostKeyChecking=no'
```

## Get the SSH Keys from the Jenkins Controller

For Jenkins to connect to the agent, the Controller needs an SSH key, and the Agent needs to trust it.

1. SSH into your Jenkins Controller:

```bash
ssh root@192.168.100.52
```
2. Switch to the jenkins user (which was created automatically when you installed Jenkins):

```bash
su - jenkins -s /bin/bash
```
3. Generate an SSH key pair for the Jenkins user (press Enter for all prompts to accept defaults):

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
```

4. Copy the PUBLIC key (you will need this for the Ansible playbook):


```bash
cat ~/.ssh/id_rsa.pub
```
(Highlight and copy this output. It starts with ssh-rsa AAAA...)


5. Copy the PRIVATE key (you will paste this into the Jenkins UI shortly):

```bash
cat ~/.ssh/id_rsa
```
(Highlight and copy the entire output, including -----BEGIN OPENSSH PRIVATE KEY----- and -----END OPENSSH PRIVATE KEY-----)

6. Type exit twice to get back to your automation container.


## Write the Agent Playbook

Now, back in your automation container, create the playbook for the agent:

agent.yml

A Quick Verification Before Running

```
ssh root@192.168.100.52 "ls -la /var/lib/jenkins/.ssh/"
```

If you see id_rsa and id_rsa.pub in the output, you are good to go! (If you don't, you need to SSH into the controller, run su - jenkins -s /bin/bash, and run ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N "" first).


## Run the Playbook
Now execute the playbook:

```bash
ansible-playbook -i inventory.ini agent.yml
```

You should see Ansible run through both plays:

It will hit the Controller, grab the key, and show ok for set_fact.

It will move to the Agent, install Docker, and write the key.


## Retrieve the Private Key from the Controller

Go back to your automation container terminal and run these commands:

1. SSH into the Controller:

```bash
ssh root@192.168.100.52
```

2. Switch to the jenkins user:

```bash
su - jenkins -s /bin/bash
```

3. Print the private key:

```bash
cat ~/.ssh/id_rsa
```

4. Copy the entire output. It must include the

```text
 -----BEGIN OPENSSH PRIVATE KEY----- line at the top and the -----END OPENSSH PRIVATE KEY----- line at the bottom.
```

5. Type exit twice to return to your automation container.

## Add the Node in Jenkins UI

Open your laptop's browser and go to http://192.168.100.52:8080.

1. Click Manage Jenkins (on the left menu).

2. Click Nodes.

3. Click the + New Node button (or "New Item").

4. Node name: docker-agent

5. Select Permanent Agent and click Create.

6. Fill in the configuration exactly like this:

    - of executors: 2

    - Remote root directory: /home/jenkins

    - Labels: docker-linux

    - Usage: Select Only build jobs with label expressions matching this node

    - Launch method: Select Launch agents via SSH

    - Host: 192.168.100.53

    - Credentials: Click + Add -> Jenkins

      - Kind: SSH Username with private key

      - ID: jenkins-agent-ssh

      - Username: jenkins

      - Private Key: Select Enter directly, click the Add button that appears, and paste the private key you copied in Step 1.

      - Click Add at the bottom of the credential popup.

    - Host Key Verification Strategy: Select Non verifying verification strategy (since it's a local lab).

7. Click Save at the bottom.

## Watch it Connect
You will be taken back to the Nodes page.

- The docker-agent will have a red ❌ next to it, and a message saying "Agent is being launched".

- Within 10 to 20 seconds, that red ❌ should turn into a green ✔️.

## Test Docker on the Agent

Once the agent is green, let's verify it can actually run Docker builds.

1. Click on the docker-agent name.

2. Click on System Information on the left menu.

3. Scroll down to the environment variables. You should see DOCKER_HOST or similar if Docker is connected, but the best test is actually running a job.


# Task 5: Connect the Core Loop

🦊 Step 1: Create the Repository in Gitea
1. Open your browser and go to Gitea: http://192.168.100.51:3000

2. Log in with the admin account you created earlier.

3. Click the + icon in the top right and select New Repository.

4. Repository Name: hello-devsecops

5. Visibility: Keep it Public (for now, to make Jenkins connection easier).

6. Check the box for Initialize Repository (with a README).

7. Click Create Repository.


🧩 Step 2: Install Required Jenkins Plugins
.Jenkins needs to know how to talk to Gitea.

1. Go to Jenkins: http://192.168.100.52:8080

2. Click Manage Jenkins -> Plugins -> Available plugins.

3. Search for Gitea and check the box. (Also search for Docker Pipeline and Docker to ensure they are installed, though they usually are by default).

4. Click Install and restart Jenkins when prompted.

🔑 Step 3: Add Gitea Credentials to Jenkins
Jenkins needs permission to clone your private code (even if the repo is public, it's good practice to use credentials).

1. Go to Gitea -> Click your Profile icon (top right) -> Settings -> Applications.

2. Under Manage Access Tokens, click Generate New Token.

3. Name it jenkins and give it all permissions (for lab purposes). Click Generate Token.

4. Copy the token immediately.

5. Go to Jenkins -> Manage Jenkins -> Credentials -> System -> Global credentials (unrestricted).

6. Click + Add Credentials.

  - Kind: Username with password

  - Scope: Global

  - Username: your_gitea_admin_username

  - Password: paste_the_token_here

  - ID: gitea-token

  - Description: Gitea Access Token

7. Click Create.

📜 Step 4: Create the Jenkinsfile
The Jenkinsfile is the code that tells Jenkins what to do.

1. Go back to your browser and open the hello-devsecops repo in Gitea.

2. Click New File (next to the file list).

3. Name the file Jenkinsfile (no extension).

4. Paste this code into the editor:

```groovy
pipeline {
    // This tells Jenkins to ONLY run this on our new Docker agent
    agent { label 'docker-linux' }

    stages {
        stage('Verify Environment') {
            steps {
                echo 'Hello from the DevSecOps Pipeline!'
                sh 'whoami'
                sh 'docker --version'
            }
        }
        
        stage('Test Docker Execution') {
            steps {
                echo 'Testing Docker capability on the agent...'
                sh 'docker run --rm hello-world'
            }
        }
    }
    
    post {
        success {
            echo 'Pipeline succeeded! The Core Loop is closed.'
        }
    }
}
```
5. Click Commit Changes.

🏗️ Step 5: Create the Jenkins Pipeline Job
1. Go to Jenkins Dashboard -> Click New Item.

2. Name: hello-devsecops-pipeline

3. Select Multibranch Pipeline (this is a production best practice, as it will automatically detect branches and PRs).

4. Click OK.

5. Under Branch Sources, click Add source -> Git.

6. Project Repository: http://192.168.100.51:3000/YOUR_GITEA_USERNAME/hello-devsecops.git

7. Credentials: Select the gitea-token you created in Step 3.

8. Scroll down to Scan Multibranch Pipeline Triggers and check Periodically if not otherwise run (set to 1 minute) — this is a backup in case webhooks fail.

9. Click Save.

Jenkins will immediately scan the repository, find the Jenkinsfile, and trigger the first build automatically!


🪝 Step 6: Configure the Gitea Webhook (The Magic)
Right now, Jenkins scans periodically. We want Jenkins to build the second you push code. We do this with a webhook.

1. Go to Gitea -> your hello-devsecops repo -> Settings -> Webhooks.

2. Click Add Webhook -> Gitea.

3. Target URL: http://192.168.100.52:8080/gitea-webhook/post

4. Click Add Webhook.


🏁 Test the Core Loop
Now, let's trigger the loop:

1. In Gitea, click on your README.md file and click the Edit button (pencil icon).

2. Add a line: Triggering the webhook!

3. Click Commit Changes.

What should happen now:

1. Gitea sends a Webhook payload to Jenkins.

2. Jenkins wakes up, sees a new commit, and queues a build.

3. Because the Jenkinsfile says agent { label 'docker-linux' }, Jenkins sends the job to 192.168.100.53.

4. The Agent pulls the code, runs docker --version, and runs docker run hello-world.

5. Everything turns Blue/Green in Jenkins.