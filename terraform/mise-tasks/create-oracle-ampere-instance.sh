#!/usr/bin/env bash

# Keep trying for a long time
for _ in $(seq 1 100); do
    # ADs 1 and 2 are the only ones supporting VM.Standard.A1.Flex
    for i in $(seq 0 1); do
        if terraform apply -auto-approve -var="availability_domain_index=$i"; then
            echo "Instance was created successfully!"
            exit 0
        fi
        terraform destroy -auto-approve -var="availability_domain_index=$i" 2>/dev/null
        ad_num=$i + 1
        echo "AD $ad_num is unavailable. Trying again in 2 seconds..."
        sleep 2
    done
    echo "Unable to create the instance: No ADs were available. Retrying in 3 seconds..."
    sleep 3
done

echo "Given up trying to create the instance: All availability domains are full"
exit 1
