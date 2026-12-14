# Keep the lab checkout and the unfree IDE out of the normal plugin build.
{lab}: let
  research = builtins.getFlake "git+file://${toString lab}";
  project = builtins.getFlake "git+file://${toString ../.}";
  pkgs = research.inputs.nixpkgs.legacyPackages.x86_64-linux;
  idea = research.packages.x86_64-linux.idea;
  kanso = project.packages.x86_64-linux.default;
  scala = builtins.fromJSON (builtins.readFile "${project}/intellij/${idea.buildNumber}/scala-plugin.json");
  sdk = pkgs.scala_2_13;
in
  pkgs.testers.runNixOSTest {
    name = "kanso-idea";
    nodes.machine = {
      imports = [research.nixosModules.default];
      virtualisation = {
        cores = 4;
        memorySize = 8192;
        diskSize = 8192;
        restrictNetwork = true;
      };
      networking.useDHCP = false;
      users.users.alice.isNormalUser = true;
      intellijLab = {
        enable = true;
        user = "alice";
        package = idea;
        resolution = "2440x1600";
        mcpServer.enable = false;
        devShellSdk.enable = true;
        trustedPaths = ["/home/alice/kanso-jetbrains"];
        pluginLock = "${research}/tests/scala-maven/plugins.lock.json";
        extraPlugins = [(pkgs.runCommand "kanso.jar" {} "ln -s ${kanso}/*.jar $out")];
      };
      # Give the sample a real module and Scala SDK without a network import.
      environment.variables.JAVA_HOME = pkgs.jdk17.home;
      environment.etc."kanso-module/modules.xml".text = ''
        <project version="4">
          <component name="ProjectModuleManager">
            <modules>
              <module fileurl="file://$PROJECT_DIR$/kanso-jetbrains.iml" filepath="$PROJECT_DIR$/kanso-jetbrains.iml" />
            </modules>
          </component>
        </project>
      '';
      environment.etc."kanso-module/kanso-jetbrains.iml".text = ''
        <module type="JAVA_MODULE" version="4">
          <component name="NewModuleRootManager" inherit-compiler-output="true">
            <content url="file://$MODULE_DIR$">
              <sourceFolder url="file://$MODULE_DIR$/tests" isTestSource="false" />
            </content>
            <orderEntry type="jdk" jdkName="devshell" jdkType="JavaSDK" />
            <orderEntry type="sourceFolder" forTests="false" />
            <orderEntry type="module-library">
              <library name="scala-sdk-${sdk.version}" type="Scala">
                <properties>
                  <language-level>Scala_2_13</language-level>
                  <compiler-classpath>
                    <root url="file://${sdk}/lib/scala-compiler.jar" />
                    <root url="file://${sdk}/lib/scala-library.jar" />
                    <root url="file://${sdk}/lib/scala-reflect.jar" />
                  </compiler-classpath>
                </properties>
                <CLASSES><root url="jar://${sdk}/lib/scala-library.jar!/" /></CLASSES>
              </library>
            </orderEntry>
          </component>
        </module>
      '';
      # Use IDEA's own HiDPI zoom and keep transient balloons out of the gallery.
      environment.etc."kanso-options/other.xml".text = ''
        <application>
          <component name="NotRoamableUiSettings">
            <option name="ideScale" value="2.0" />
          </component>
        </application>
      '';
      environment.etc."kanso-options/editor-font.xml".text = ''
        <application>
          <component name="DefaultFont">
            <option name="FONT_SIZE_2D" value="15.0" />
          </component>
        </application>
      '';
      environment.etc."kanso-options/notifications.xml".text = ''
        <application>
          <component name="NotificationConfiguration" showBalloons="false" />
        </application>
      '';
      environment.etc."kanso-jetbrains".source = project.outPath;
    };

    testScript = ''
      import json
      from pathlib import Path

      product = json.loads(Path("${idea}/${idea.pname}/product-info.json").read_text())
      assert product["buildNumber"] == "${idea.buildNumber}", product["buildNumber"]
      print(f"IntelliJ IDEA {product['version']} ({product['buildNumber']})")
      machine.wait_for_unit("intellij-lab-xvfb.service")
      machine.succeed(
          "su - alice -c 'set -e; mkdir -p kanso-jetbrains/.idea lab/config/options; "
          "cp /etc/kanso-module/modules.xml kanso-jetbrains/.idea/; "
          "cp /etc/kanso-module/kanso-jetbrains.iml kanso-jetbrains/; "
          "cp -r /etc/kanso-jetbrains/{intellij,palette,screenshots,scripts,src,tests,README.md,LICENSE,flake.*} kanso-jetbrains/; "
          "chmod -R u+w kanso-jetbrains; cp /etc/kanso-options/*.xml lab/config/options/'",
          "su - alice -c 'INTELLIJ_LAB_STATE=$HOME/lab nohup intellij-lab-run $HOME/kanso-jetbrains >$HOME/ide.out 2>&1 &'",
      )
      idea_log = "/home/alice/lab/log/idea.log"
      try:
          machine.wait_until_succeeds(f"grep -Fq 'Post-startup activities under progress took' {idea_log}", timeout=120)
          loaded = machine.succeed(f"grep -F 'Loaded custom plugins:' {idea_log}")
          assert "(io.github.midsorbet.kanso, ${kanso.version})" in loaded, loaded
          assert "(org.intellij.scala, ${scala.version})" in loaded, loaded
          machine.succeed("su - alice -c 'DISPLAY=:99 IDEA_PROPERTIES=$HOME/lab/idea.properties "
                          "IDEA_VM_OPTIONS=$HOME/lab/config/idea64.vmoptions "
                          "timeout 180 intellij-idea ideScript $HOME/kanso-jetbrains/tests/themes.groovy'")
          for key in json.loads(Path("${../palette/kanso.json}").read_text())["themes"]:
              path = f"/home/alice/{key}.png"
              machine.succeed(f"test -s {path}")
              machine.copy_from_machine(path)
      except Exception:
          print(machine.execute(f"cat /home/alice/ide.out; tail -n 100 {idea_log}")[1])
          raise
    '';
  }
