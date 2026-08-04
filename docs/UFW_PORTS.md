# UFW Ports

Allow SSH first so you do not lock yourself out:

```bash
sudo ufw allow OpenSSH
```

## Control-plane

```bash
sudo ufw allow 6443/tcp
sudo ufw allow 2379:2380/tcp
sudo ufw allow 10250/tcp
sudo ufw allow 10257/tcp
sudo ufw allow 10259/tcp
```

## Worker nodes

```bash
sudo ufw allow 10250/tcp
sudo ufw allow 10256/tcp
sudo ufw allow 179/tcp
sudo ufw allow 30000:32767/tcp
sudo ufw allow 30000:32767/udp
```

Ports `30000-32767` are the default Kubernetes NodePort service range.

Then enable and check:

```bash
sudo ufw enable
sudo ufw status
```
