sudo virt-install     \
    --connect qemu:///system     \
    --virt-type kvm     \
    --name ubuntu-24.04.5-live-server-amd64     \
    --memory 2048     \
    --disk size=1000,sparse=true     \
    --graphics vnc     \
    --os-variant ubuntu25.04     \
    --cdrom /run/media/y/BACKUP_1/MY_OS/Ubuntu/26/ubuntu-24.04.5-live-server-amd64.iso
    
  
