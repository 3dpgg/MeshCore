Vagrant.configure("2") do |config|
   config.vm.provider "docker" do |d|
      d.build_dir = "."
      d.has_ssh = true
   end
   config.vm.synced_folder ".", "/home/vagrant/Meshcore"
   config.vm.provision "file", source: "~/.vimrc", destination: "/home/vagrant/"
   config.vm.provision "file", source: "~/.vim", destination: "/home/vagrant/"
end
