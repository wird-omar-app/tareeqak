# Sources for the 3D assets

The sedan and bed were generated for this game in Tripo Studio on December 18, 2026, then exported as GLB. They are generated models, not stock or marketplace downloads. The sedan is an unbranded concept; the bed is based on the apartment's design direction.

| Asset in project | Original handoff | Geometry | Original SHA-256 |
| --- | --- | ---: | --- |
| `assets/tripo/sedan.glb` | `car_1k.glb` | 2,950 triangles | `ce8acf83994c5ed06ce21433fe71a4fade342b81d4f37be7075fd7f98004f680` |
| `assets/tripo/bed.glb` | `bed_1k.glb` | 3,000 triangles | `83019323e8b21726a88d2879c4e056f4f3eb5cc584998aedf571ec825f88bd1d` |

Godot's importer regenerates tangents after the invalid zero-valued tangent attribute is removed from the exported model. The vertex geometry and materials are unchanged. Android texture imports are capped at 512 pixels per side and use lossy compression; source images are retained at 1024 pixels.

Tripo Studio terms and Legal Center, verified December 18, 2026:
- [Terms of User Agreement, section 5.2.1](https://www.tripo3d.ai/terms)
- [Tripo Studio Legal Center](https://studio.tripo3d.ai/sitehost-legal/legal-center/)

The current Studio terms allow use, modification, and distribution of Free Outputs and do not require attribution. They do not grant rights in third-party input material, trademarks, or other rights, and they preserve applicable AI-content labeling duties. The two assets are identified here as AI-generated.
