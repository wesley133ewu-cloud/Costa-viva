using UnityEngine;

public class CostaVivaCameraFollow : MonoBehaviour
{
    [SerializeField] Transform target;
    [SerializeField] Vector3 offset = new Vector3(0f, 2.8f, -5.2f);
    [SerializeField] float followSmooth = 12f;
    [SerializeField] float lookHeight = 1.45f;
    CostaVivaPlayerController player;

    void Start()
    {
        if (target != null) player = target.GetComponent<CostaVivaPlayerController>();
    }

    void LateUpdate()
    {
        if (target == null) return;
        float yaw = player != null ? player.Yaw : target.eulerAngles.y;
        float pitch = player != null ? player.Pitch : 10f;
        Quaternion rotation = Quaternion.Euler(pitch, yaw, 0f);
        Vector3 desired = target.position + rotation * offset;
        transform.position = Vector3.Lerp(transform.position, desired, followSmooth * Time.deltaTime);
        transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(target.position + Vector3.up * lookHeight - transform.position), followSmooth * Time.deltaTime);
    }

    public void SetTarget(Transform newTarget)
    {
        target = newTarget;
        player = target != null ? target.GetComponent<CostaVivaPlayerController>() : null;
    }
}
