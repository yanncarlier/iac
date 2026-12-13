sudo virt-install     \
    --connect qemu:///system     \
    --virt-type kvm     \
    --name btcpay4     \
    --memory 2048     \
    --disk size=20,sparse=true     \
    --graphics vnc     \
    --os-variant ubuntu25.04     \
    --cdrom ./ubuntu-26.04.1-live-server-amd64.iso
    
  
