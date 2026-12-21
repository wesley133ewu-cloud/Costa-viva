using UnityEngine;

[RequireComponent(typeof(CharacterController))]
public class CostaVivaPlayerController : MonoBehaviour
{
    [Header("Movimento")]
    [SerializeField] float walkSpeed = 3.2f;
    [SerializeField] float runSpeed = 5.8f;
    [SerializeField] float jumpHeight = 1.15f;
    [SerializeField] float gravity = -22f;
    [Header("Câmera")]
    [SerializeField] Transform cameraTransform;
    [SerializeField] float touchLookSensitivity = 0.12f;
    CharacterController controller;
    Vector3 verticalVelocity;
    float yaw;
    float pitch;
    int lookFinger = -1;

    void Awake()
    {
        controller = GetComponent<CharacterController>();
        if (cameraTransform == null && Camera.main != null) cameraTransform = Camera.main.transform;
        yaw = transform.eulerAngles.y;
    }

    void Update()
    {
        ReadLook();
        float x = Input.GetAxisRaw("Horizontal");
        float z = Input.GetAxisRaw("Vertical");
        bool running = Input.GetKey(KeyCode.LeftShift);
        Vector2 move = new Vector2(x, z);
        if (move.sqrMagnitude > 1f) move.Normalize();

        Vector3 forward = Quaternion.Euler(0f, yaw, 0f) * Vector3.forward;
        Vector3 right = Quaternion.Euler(0f, yaw, 0f) * Vector3.right;
        Vector3 planar = (forward * move.y + right * move.x) * (running ? runSpeed : walkSpeed);

        if (controller.isGrounded && verticalVelocity.y < 0f) verticalVelocity.y = -2f;
        if (controller.isGrounded && Input.GetButtonDown("Jump"))
            verticalVelocity.y = Mathf.Sqrt(jumpHeight * -2f * gravity);
        verticalVelocity.y += gravity * Time.deltaTime;
        controller.Move((planar + verticalVelocity) * Time.deltaTime);

        if (planar.sqrMagnitude > 0.05f)
            transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(planar), 12f * Time.deltaTime);
    }

    void ReadLook()
    {
        if (Input.GetMouseButton(1))
        {
            yaw += Input.GetAxis("Mouse X") * 3f;
            pitch -= Input.GetAxis("Mouse Y") * 2f;
        }
        if (Input.touchCount == 0) { lookFinger = -1; return; }
        foreach (Touch t in Input.touches)
        {
            if (t.phase == TouchPhase.Began && t.position.x > Screen.width * 0.48f) lookFinger = t.fingerId;
            if (t.fingerId == lookFinger && t.phase == TouchPhase.Moved)
            {
                yaw += t.deltaPosition.x * touchLookSensitivity;
                pitch -= t.deltaPosition.y * touchLookSensitivity;
            }
            if (t.fingerId == lookFinger && (t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled)) lookFinger = -1;
        }
        pitch = Mathf.Clamp(pitch, -25f, 65f);
    }

    public float Yaw => yaw;
    public float Pitch => pitch;
}
