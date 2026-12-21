using UnityEngine;

public class CostaVivaBootstrap : MonoBehaviour
{
    [Header("Cena de protótipo — substitua pelos assets finais")]
    [SerializeField] bool createGroundIfMissing = true;
    [SerializeField] Vector3 groundSize = new Vector3(500f, 1f, 500f);

    void Awake()
    {
        if (createGroundIfMissing && GameObject.Find("CostaViva_Ground") == null)
        {
            GameObject ground = GameObject.CreatePrimitive(PrimitiveType.Cube);
            ground.name = "CostaViva_Ground";
            ground.transform.position = new Vector3(0f, -0.5f, 0f);
            ground.transform.localScale = groundSize;
        }
        if (GameObject.Find("CostaViva_Sun") == null)
        {
            GameObject sun = new GameObject("CostaViva_Sun");
            Light light = sun.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.1f;
            sun.transform.rotation = Quaternion.Euler(45f, -30f, 0f);
        }
    }
}
