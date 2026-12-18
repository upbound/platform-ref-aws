import models.io.upbound.awsm.v1beta1 as awsv1beta1
import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.io.upbound.platform.aws.v1alpha1 as platformawsv1alpha1
import models.io.upbound.platform.v1alpha1 as platformv1alpha1
import models.io.upbound.platformref.aws.v1alpha1 as platformrefawsv1alpha1
import models.io.crossplane.pkg.v1 as pkgv1


_items = [
    metav1alpha1.E2ETest{
        metadata.name: "e2etest-cluster"
        spec= {
            crossplane.autoUpgrade.channel: "None"
            crossplane.version = "2.0.2-up.5"
            defaultConditions: ["Ready"]
            manifests: [
                # Cluster test instance (XR)
                platformrefawsv1alpha1.Cluster{
                    metadata= {
                        name: "test-cluster-e2e"
                        namespace: "default"
                        labels: {
                            "platform.upbound.io/deletion-ordering": "enabled"
                        }
                    }
                    spec= {
                        parameters= {
                            id: "test-cluster-e2e"
                            region: "eu-central-1"
                            version: "1.33"
                            providerConfigName: "default"
                            nodes= {
                                count: 3 # Single node is not enough for e2e test with lb-controller and rest of the helm charts
                                instanceType: "t3.small"
                            }
                            operators= {
                                flux= {
                                    version: "2.16.4"
                                }
                                fluxSync= {
                                    version: "1.13.4"
                                }
                                prometheus= {
                                    version: "76.3.0"
                                }
                            }
                            gitops= {
                                git= {
                                    interval: "5m0s"
                                    timeout: "60s"
                                    # Plain Kubernetes objects: the EKS cluster has no Crossplane,
                                    # and the sync Release waits for the Kustomization to become
                                    # Ready, so this proves Flux syncs.
                                    url: "https://github.com/upbound/platform-ref-aws/"
                                    path: "./tests/fixtures/flux-sync"
                                    ref= {
                                        name: "refs/heads/main"
                                    }
                                }
                            }
                        }
                    }
                },

                # 2. Database XR (MariaDB)
                platformawsv1alpha1.SQLInstance{
                    metadata = {
                        name: "test-cluster-e2e-db-mariadb"
                        namespace: "default"
                    }
                    spec = {
                        parameters = {
                            providerConfigName: "default"
                            region: "eu-central-1"
                            engine: "mariadb"
                            engineVersion: "10.11.14"
                            storageGB: 5
                            autoGeneratePassword: True
                            passwordSecretRef = {
                                name: "mariadbsecret"
                                key: "password"
                            }
                            networkRef = {
                                id: "test-cluster-e2e"
                            }
                        }
                    }
                },

                # 3. App XR (Ghost blog application)
                platformv1alpha1.App{
                    metadata = {
                        name: "test-cluster-e2e-ghost"
                        namespace: "default"
                        labels = {
                            "platform.upbound.io/deletion-ordering": "enabled"
                        }
                    }
                    spec = {
                        parameters = {
                            providerConfigName: "test-cluster-e2e"
                            helm = {
                                wait: False
                                chart = {
                                    name: "ghost"
                                    repo: "https://charts.bitnami.com/bitnami"
                                    version: "21.1.18"
                                }
                                values = {
                                    ingress = {
                                        annotations = {
                                            "alb.ingress.kubernetes.io/scheme": "internet-facing"
                                            "alb.ingress.kubernetes.io/target-type": "ip"
                                        }
                                        enabled: True
                                        ingressClassName: "alb"
                                    }
                                    service = {
                                        type: "ClusterIP"
                                    }
                                }
                            }
                            passwordSecretRef = {
                                name: "test-cluster-e2e-db-mariadb-sql"
                                namespace: "default"
                            }
                        }
                    }
                }
            ]
            initResources: [
                # Provider family for AWS (workaround for ProviderConfig RBAC)
                pkgv1.Provider {
                    metadata = {
                        name: "upbound-provider-family-aws"
                    }
                    spec = {
                        package: "xpkg.upbound.io/upbound/provider-family-aws:v2.10.0"
                    }
                }
            ]
            extraResources = [
                # AWS ProviderConfig for AWS resources
                awsv1beta1.ProviderConfig{
                    metadata = {
                        name = "default"
                        namespace = "default"
                    }
                    spec = {
                        credentials = {
                            source = "Upbound"
                            upbound = {
                                webIdentity = {
                                    roleARN = "arn:aws:iam::609897127049:role/solutions-e2e-provider-aws"
                                }
                            }
                        }
                    }
                }
            ]
            skipDelete: False
            timeoutSeconds: 7200
        }
    }
]
items= _items
