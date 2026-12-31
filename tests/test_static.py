"""Offline validation: python3 -m unittest discover -s tests -v (PyYAML required)."""
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest
import yaml

ROOT = Path(__file__).resolve().parents[1]

class TestAWSStarter(unittest.TestCase):
    def test_yaml_parses(self):
        files = list(ROOT.rglob("*.yaml")) + list(ROOT.rglob("*.yml"))
        for path in files:
            with self.subTest(path=path.name):
                docs = list(yaml.safe_load_all(path.read_text()))
                self.assertTrue(docs and all(isinstance(d, dict) for d in docs))

    def test_shell_syntax(self):
        for path in (ROOT / "scripts").glob("*.sh"):
            with self.subTest(path=path.name):
                subprocess.run(["bash", "-n", str(path)], check=True)

    def test_app_manifest_links(self):
        docs = list(yaml.safe_load_all((ROOT/"k8s/app.yaml").read_text()))
        deps = {d["metadata"]["name"]: d for d in docs if d["kind"] == "Deployment"}
        svcs = {d["metadata"]["name"]: d for d in docs if d["kind"] == "Service"}
        self.assertEqual(set(deps), {"vote","result","worker","redis","db"})
        self.assertEqual(set(svcs), {"vote","result","redis","db"})
        for name,d in deps.items():
            labels = d["spec"]["template"]["metadata"]["labels"]
            self.assertEqual(d["spec"]["selector"]["matchLabels"], labels)
            self.assertEqual(labels["app"],name)
            self.assertTrue(d["spec"]["template"]["spec"]["containers"][0]["resources"]["requests"])
        for name, s in svcs.items():
            self.assertEqual(s["spec"]["type"],"ClusterIP")
            dep = deps[name]
            self.assertEqual(s["spec"]["selector"],dep["spec"]["template"]["metadata"]["labels"])
            ports = {p["name"] for p in dep["spec"]["template"]["spec"]["containers"][0]["ports"]}
            self.assertIn(s["spec"]["ports"][0]["targetPort"], ports)
        self.assertEqual(svcs["db"]["spec"]["ports"][0]["port"],5432)
        self.assertEqual(svcs["redis"]["spec"]["ports"][0]["port"],6379)
        self.assertEqual(deps["db"]["spec"]["template"]["spec"]["volumes"][0]["emptyDir"],{})

    def test_compose_and_ci(self):
        services = yaml.safe_load((ROOT/"compose.yaml").read_text())["services"]
        self.assertEqual(set(services),{"vote","result","worker","redis","db"})
        for name in ("vote","result","worker"):
            self.assertEqual(services[name]["build"],f"./upstream/{name}")
            self.assertEqual(services[name]["image"],f"project29-{name}:local")
        for name in ("vote","result"):
            self.assertTrue(all(p.startswith("127.0.0.1:") for p in services[name]["ports"]))
        for name in ("worker","redis","db"):
            self.assertNotIn("ports",services[name])
        w = yaml.load((ROOT/".github/workflows/ci-gitops.yml").read_text(),Loader=yaml.BaseLoader)
        self.assertEqual(w["on"]["push"]["branches"],["main"])
        self.assertNotIn("k8s/**",w["on"]["push"]["paths"])
        self.assertEqual(w["jobs"]["build-test-publish"]["permissions"]["id-token"],"none")
        self.assertEqual(w["jobs"]["update-gitops"]["needs"],"build-test-publish")
        self.assertEqual(w["jobs"]["update-gitops"]["permissions"]["contents"],"write")
        self.assertNotIn("AWS_ROLE_ARN",(ROOT/".github/workflows/ci-gitops.yml").read_text())
        self.assertNotIn("aws-actions/configure-aws-credentials",(ROOT/".github/workflows/ci-gitops.yml").read_text())
        self.assertIn("secrets.DOCKERHUB_TOKEN",(ROOT/".github/workflows/ci-gitops.yml").read_text())
        self.assertNotIn("--force",(ROOT/".github/workflows/ci-gitops.yml").read_text())

    def test_gitops_image_writer(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            (root/"k8s").mkdir(); (root/"scripts").mkdir()
            script=root/"scripts/update-images.sh"
            shutil.copy(ROOT/"scripts/update-images.sh",script)
            namespace="demo-user"
            sha="abcdef0123456789abcdef0123456789abcdef01"
            subprocess.run(["bash",str(script),namespace,sha],check=True)
            k=yaml.safe_load((root/"k8s/kustomization.yaml").read_text())
            self.assertEqual(k["namespace"],"voting")
            self.assertEqual({i["name"] for i in k["images"]},{"voting-vote","voting-result","voting-worker"})
            for i in k["images"]:
                self.assertEqual(i["newName"], "docker.io/"+namespace+"/vottingapp-"+i["name"].removeprefix("voting-"))
                self.assertEqual(i["newTag"],sha)
            before=(root/"k8s/kustomization.yaml").read_bytes()
            invalid=subprocess.run(["bash",str(script),"bad/namespace",sha],capture_output=True)
            self.assertNotEqual(invalid.returncode,0)
            self.assertEqual(before,(root/"k8s/kustomization.yaml").read_bytes())

    def test_eks_and_argocd(self):
        c=yaml.safe_load((ROOT/"infra/eks.example.yaml").read_text())
        self.assertEqual(c["metadata"]["region"],"ap-south-1")
        self.assertEqual(c["vpc"]["nat"]["gateway"],"Disable")
        self.assertEqual(c["vpc"]["publicAccessCIDRs"],["REPLACE_WITH_YOUR_PUBLIC_IPV4/32"])
        self.assertFalse(c["managedNodeGroups"][0]["ssh"]["allow"])
        a=yaml.safe_load((ROOT/"argocd/application.example.yaml").read_text())
        self.assertEqual(a["spec"]["source"]["path"],"k8s")
        self.assertEqual(a["spec"]["destination"]["namespace"],"voting")
        self.assertTrue(a["spec"]["syncPolicy"]["automated"]["selfHeal"])

if __name__=="__main__":
    unittest.main()
